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

/// A node of a tree whose received properties `DependencyTreeGenerator.collectReceivedProperties(from:cache:)` collects:
/// a scope, or the record a frozen mock scope map holds of one (`ScopeRecordNode`), which reads what the scope's walk
/// reads from the record alone, so that promotion's records path folds what each record's tree receives with no scope
/// (`DependencyTreeGenerator.promotionRecordFacts(of:in:erasedToConcreteTypeMap:emittingModule:receivedPropertiesCache:)`).
protocol ReceivedPropertiesNode {
	/// The node's identity, by which a cache of received properties keys it.
	var nodeIdentifier: ObjectIdentifier { get }
	/// See `Scope.instantiable`.
	var instantiable: Instantiable { get }
	/// See `Scope.publicMockCall`.
	var publicMockCall: PublicMockCall? { get }
	/// The node of each child the node instantiates, in the order of its properties to generate.
	var builtChildren: [Self] { get }
	/// The declarations the walk reads (`DependencyTreeGenerator.ScopeDeclarations`).
	var receivedPropertiesDeclarations: DependencyTreeGenerator.ScopeDeclarations { get }
	/// The fills whose trees the walk walks after every child's, each with the properties the fill declares
	/// (`ScopeGenerator.structBindings(ofFillOf:passedByPublicMockCall:labelsSomeInnerRouteLacks:)`'s `hiddenFromCaller`):
	/// a seam call's fills, in a production tree, call no public mock, so only a public mock call's are walked, unless the
	/// walk asks what a seam's fill receives (`ReceivedPropertiesCache.walksSeamCallFills`). The call hands a fill no memo a
	/// route on a carried route hands it (`ScopeGenerator.FillDispatcher.memosHanded(toFills:ofPublicMockCall:labelsReadOnlyAsPlaceField:readingSendableWrapper:among:)`),
	/// which the tree decides from the call's dispatchers as it builds the fills, after this walk, and which the per-type
	/// facts pass (`FillsOfCall.structBindings(dispatchers:receivedByFillTarget:)`): a fill that takes one binds the place's field here,
	/// which a seam's fill's `optionalLazilyInstantiatedLabels` alone reads.
	func fills(walksSeamCallFills: Bool) -> [(scope: Self, fieldForms: Set<Property>)]
}

extension Scope: ReceivedPropertiesNode {
	var nodeIdentifier: ObjectIdentifier {
		ObjectIdentifier(self)
	}

	var builtChildren: [Scope] {
		propertiesToGenerate.compactMap(\.builtScope)
	}

	var receivedPropertiesDeclarations: DependencyTreeGenerator.ScopeDeclarations {
		DependencyTreeGenerator.ScopeDeclarations(scope: self)
	}

	func fills(walksSeamCallFills: Bool) -> [(scope: Scope, fieldForms: Set<Property>)] {
		var fills = [(scope: Scope, fieldForms: Set<Property>)]()
		if publicMockCall != nil || walksSeamCallFills && seamCall != nil {
			let innerScopeReaders = calledBuilders.map { InnerScopeReaders(enumsByKey: $0.enumsByKey) }
			for case let .fill(hole, fillScope) in holeArguments {
				fills.append((fillScope, ScopeGenerator.structBindings(ofFillOf: hole, passedByPublicMockCall: publicMockCall != nil, labelsSomeInnerRouteLacks: innerScopeReaders?.labelsSomeInnerRouteLacks(of: hole) ?? []).hiddenFromCaller))
			}
		}
		return fills
	}
}

/// A record of a frozen mock scope map, read as the scope it was frozen from, with the table that resolves its children and
/// fills: its fills' labels some inner route lacks are the ones the record found when it was made
/// (`ScopeRecord.labelsSomeInnerRouteLacksBySite`), which are the scope's.
struct ScopeRecordNode: ReceivedPropertiesNode {
	let record: ScopeRecord
	let table: ScopeTable

	var nodeIdentifier: ObjectIdentifier {
		ObjectIdentifier(record)
	}

	var instantiable: Instantiable {
		record.instantiable
	}

	var publicMockCall: PublicMockCall? {
		record.publicMockCall
	}

	var builtChildren: [ScopeRecordNode] {
		var children = [ScopeRecordNode]()
		for case let .instantiated(_, childID, _, _) in record.propertiesToGenerate {
			children.append(ScopeRecordNode(record: table[childID], table: table))
		}
		return children
	}

	var receivedPropertiesDeclarations: DependencyTreeGenerator.ScopeDeclarations {
		DependencyTreeGenerator.ScopeDeclarations(record: record)
	}

	func fills(walksSeamCallFills: Bool) -> [(scope: ScopeRecordNode, fieldForms: Set<Property>)] {
		var fills = [(scope: ScopeRecordNode, fieldForms: Set<Property>)]()
		if record.publicMockCall != nil || walksSeamCallFills && record.seamCall != nil {
			for case let .fill(hole, fillID, _) in record.holeArguments {
				fills.append((ScopeRecordNode(record: table[fillID], table: table), ScopeGenerator.structBindings(ofFillOf: hole, passedByPublicMockCall: record.publicMockCall != nil, labelsSomeInnerRouteLacks: record.labelsSomeInnerRouteLacksBySite[hole.site, default: []]).hiddenFromCaller))
			}
		}
		return fills
	}
}
