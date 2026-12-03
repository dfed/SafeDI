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

/// What the tree of each record a production root's tree builds as a child receives from above it, folded once per module
/// from the map frozen before validation, once the walk of every route has passed its trees: the column production's check
/// of children that require one another reads (`DependencyTreeGenerator.validateChildrenDoNotRequireEachOther(inTreesRootedAt:rows:validation:countingWorkAs:)`).
/// Keyed by record, so that a reader asks it through `receivedProperties(of:)` alone and ports unchanged when the column is
/// folded by module declaration IDs. It is a type of its own, apart from the validated world, which holds none of it.
///
/// Holds one `ReceivedProperties` per child record, for as long as the module's production validation runs.
struct FrozenReceivedProperties: ReceivedPropertiesRows {
	/// Folds the column over the records the trees of `rootScopes` build as children, the only records the check asks
	/// about, from `cache`, which the comparison with the scopes then copies. Each record's children are collected, in
	/// declaration order, when the record is first met by a walk of the trees in the order the check walks them: depth
	/// first, each tree in turn, each record's first child first. What a walk collects of a scope a cycle of builders opens
	/// again depends on where the walk entered the cycle (`SafeDIToolReceivedPropertiesByComponentTests`'
	/// `generate_buildsValueAfterBuilderItReceives_…`), so the column is folded in the order the check reading the scopes
	/// collected it, not in `ScopeID` order, until the received properties are folded by module declaration IDs.
	init(
		folding frozenScopeMap: FrozenScopeMap,
		childrenInTreesOf rootScopes: [Scope],
		cache: inout DependencyTreeGenerator.ReceivedPropertiesCache,
	) {
		table = frozenScopeMap.table
		var scopeByRecord = [ObjectIdentifier: Scope]()
		for scope in rootScopes.isEmpty ? [] : frozenScopeMap.scopesInIDOrder {
			if let record = frozenScopeMap.record(of: scope) {
				scopeByRecord[ObjectIdentifier(record)] = scope
			}
		}
		var reached = Set<ObjectIdentifier>()
		var receivedPropertiesByRecord = [ObjectIdentifier: DependencyTreeGenerator.ReceivedProperties]()
		for rootRecord in rootScopes.compactMap({ frozenScopeMap.record(of: $0) }) {
			var recordsToReach = [rootRecord]
			while let record = recordsToReach.popLast() {
				guard reached.insert(ObjectIdentifier(record)).inserted else { continue }
				let firstChildIndex = recordsToReach.endIndex
				for case let .instantiated(_, childID, _, _) in record.propertiesToGenerate {
					let child = table[childID]
					if receivedPropertiesByRecord[ObjectIdentifier(child)] == nil, let childScope = scopeByRecord[ObjectIdentifier(child)] {
						receivedPropertiesByRecord[ObjectIdentifier(child)] = DependencyTreeGenerator.collectReceivedProperties(from: childScope, cache: &cache)
					}
					recordsToReach.append(child)
				}
				// The record met next is the last one on the stack, so the first child goes last.
				recordsToReach.reverseElements(from: firstChildIndex)
			}
		}
		GenerationWork.record(reached.count + receivedPropertiesByRecord.count, by: .foldingFrozenReceivedProperties)
		self.receivedPropertiesByRecord = receivedPropertiesByRecord
	}

	func receivedProperties(of record: ScopeRecord) -> DependencyTreeGenerator.ReceivedProperties {
		receivedPropertiesByRecord[ObjectIdentifier(record)] ?? DependencyTreeGenerator.ReceivedProperties(received: [], onlyIfAvailable: [], requiredAliasFulfillingProperties: [], passedByPublicMockCalls: [], builtWhenNilByPublicMockCalls: [])
	}

	func declarations(of record: ScopeRecord) -> DependencyTreeGenerator.ScopeDeclarations {
		DependencyTreeGenerator.ScopeDeclarations(record: record)
	}

	func instantiatedChildren(of record: ScopeRecord) -> [(property: Property, record: ScopeRecord)] {
		var children = [(property: Property, record: ScopeRecord)]()
		for case let .instantiated(property, childID, _, _) in record.propertiesToGenerate {
			children.append((property, table[childID]))
		}
		return children
	}

	private let table: ScopeTable
	/// Each reached record's received properties, by the record's identity, which the frozen map keeps alive.
	private let receivedPropertiesByRecord: [ObjectIdentifier: DependencyTreeGenerator.ReceivedProperties]
}
