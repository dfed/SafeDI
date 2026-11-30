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

/// What promotion reads of a mock scope map's records, one set of rows per frozen map: the records path of promotion
/// (`DependencyTreeGenerator.promoteMockRoot(_:rows:)`) reads a mock root's own row, the rows of what it promotes, and
/// their received properties.
///
/// Until the facts core folds the received properties of each record once per frozen map, `ScopeRecordPromotionRows`
/// stands in for the rows: it reads `ScopeRecord` fields, and hands back what the Scope path's own reads of
/// `collectReceivedProperties` and of the constructions of a tree answered (`PromotionAnswers`).
protocol PromotionRows: Sendable {
	/// The record the map holds under `type`, or `nil` when it holds none.
	func record(forType type: TypeDescription) -> ScopeRecord?
	/// What the tree of `record` receives from above it.
	func receivedProperties(of record: ScopeRecord) -> DependencyTreeGenerator.ReceivedProperties
	/// What `record` declares for the records beneath it.
	func declarations(of record: ScopeRecord) -> DependencyTreeGenerator.ScopeDeclarations
	/// Whether a mock can build the received `property` from `record` (`DependencyTreeGenerator.mockCanBuild(_:from:)`).
	func mockCanBuild(_ property: Property, from record: ScopeRecord) -> Bool
	/// The concrete type a mock builds `property` from when no record is keyed by its type
	/// (`DependencyTreeGenerator.concreteTypeErased(to:in:)`).
	func concreteTypeErased(to property: Property) -> TypeDescription?
	/// The dependencies of `record`'s type, in declaration order.
	func dependencies(of record: ScopeRecord) -> [Dependency]
	/// The properties `record` builds, in order.
	func propertiesToGenerate(of record: ScopeRecord) -> [ScopeRecord.PropertyToGenerate]
	/// The record of each property `record` instantiates, in order.
	func children(of record: ScopeRecord) -> [ScopeRecord]
	/// The record of each fill `record`'s call of another module's public mock passes, in order; none for any other record.
	func fills(of record: ScopeRecord) -> [ScopeRecord]
	/// Each property `record` instantiates, as it builds it, with the record that builds it, in order.
	func instantiatedChildren(of record: ScopeRecord) -> [(property: Property, record: ScopeRecord)]
	/// Each place of `record`'s call, a seam's or another module's public mock's, that a fill fulfills, with the fill's
	/// record, in order.
	func holeFills(of record: ScopeRecord) -> [(hole: SeamSignature.Hole, record: ScopeRecord)]
	/// Whether this module can construct everything the tree of `record`, built as `property`, constructs, which a mock
	/// promotes a dependency the calls of other modules' public mocks build when passed `nil` only where it can.
	func constructsAccessibly(_ record: ScopeRecord, builtAs property: Property) -> Bool
}

/// What the Scope path of one mock root's promotion read of the shared received-properties cache and of the constructions
/// of a tree, by record: the stub rows hand the records path these answers, so that it walks nothing again. Inside a
/// cycle, what `collectReceivedProperties` answers depends on the state of the walk that asks, so reading the cache
/// again, or walking again, could answer otherwise than the Scope path was answered. Recorded only where a test compares
/// the two paths (`MockRootPromotionObservation.comparesRecords`). Each record keeps the first answer it was given.
struct PromotionAnswers: Sendable {
	/// Records what `collectReceivedProperties` answered for `scope`, a scope of `frozenScopeMap`'s map.
	mutating func record(_ receivedProperties: DependencyTreeGenerator.ReceivedProperties, of scope: Scope, in frozenScopeMap: FrozenScopeMap) {
		if let record = frozenScopeMap.record(of: scope), receivedPropertiesByRecord[ObjectIdentifier(record)] == nil {
			receivedPropertiesByRecord[ObjectIdentifier(record)] = receivedProperties
		}
	}

	/// Records whether this module can construct the tree of `scope`, built as `property`.
	mutating func record(constructsAccessibly: Bool, _ scope: Scope, builtAs property: Property, in frozenScopeMap: FrozenScopeMap) {
		if let record = frozenScopeMap.record(of: scope), constructsAccessiblyByRecord[ObjectIdentifier(record)]?[property] == nil {
			constructsAccessiblyByRecord[ObjectIdentifier(record), default: [:]][property] = constructsAccessibly
		}
	}

	fileprivate var receivedPropertiesByRecord = [ObjectIdentifier: DependencyTreeGenerator.ReceivedProperties]()
	fileprivate var constructsAccessiblyByRecord = [ObjectIdentifier: [Property: Bool]]()
}

/// The stub of `PromotionRows`: the fields of one frozen map's `ScopeRecord`s, and the answers the Scope path was given
/// (`PromotionAnswers`). A record the Scope path asked nothing of receives nothing and constructs accessibly, which makes
/// the two paths differ wherever the records path asks what the Scope path did not.
struct ScopeRecordPromotionRows: PromotionRows {
	init(table: ScopeTable, erasedToConcreteTypeMap: [TypeDescription: TypeDescription], answers: PromotionAnswers) {
		self.table = table
		self.erasedToConcreteTypeMap = erasedToConcreteTypeMap
		self.answers = answers
	}

	func record(forType type: TypeDescription) -> ScopeRecord? {
		table.id(forKey: type).map { table[$0] }
	}

	func receivedProperties(of record: ScopeRecord) -> DependencyTreeGenerator.ReceivedProperties {
		answers.receivedPropertiesByRecord[ObjectIdentifier(record)]
			?? DependencyTreeGenerator.ReceivedProperties(received: [], onlyIfAvailable: [], requiredAliasFulfillingProperties: [], passedByPublicMockCalls: [], builtWhenNilByPublicMockCalls: [])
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

	func dependencies(of record: ScopeRecord) -> [Dependency] {
		record.instantiable.dependencies
	}

	func propertiesToGenerate(of record: ScopeRecord) -> [ScopeRecord.PropertyToGenerate] {
		record.propertiesToGenerate
	}

	func children(of record: ScopeRecord) -> [ScopeRecord] {
		var children = [ScopeRecord]()
		for case let .instantiated(_, childID, _, _) in record.propertiesToGenerate {
			children.append(table[childID])
		}
		return children
	}

	func fills(of record: ScopeRecord) -> [ScopeRecord] {
		var fills = [ScopeRecord]()
		if record.publicMockCall != nil {
			for case let .fill(_, fillID, _) in record.holeArguments {
				fills.append(table[fillID])
			}
		}
		return fills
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

	func constructsAccessibly(_ record: ScopeRecord, builtAs property: Property) -> Bool {
		answers.constructsAccessiblyByRecord[ObjectIdentifier(record)]?[property] ?? true
	}

	private let table: ScopeTable
	private let erasedToConcreteTypeMap: [TypeDescription: TypeDescription]
	private let answers: PromotionAnswers
}
