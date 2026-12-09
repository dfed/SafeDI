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

extension TypeFactsDeclaration {
	/// One edge of a declaration: the declaration it leads to, its entry among its scope's properties to generate (or,
	/// for a fill, among its scope's hole arguments), and the hole a fill fills, `nil` for a child.
	struct Edge {
		let target: TypeFactsDeclaration
		let entry: Int32
		let filledHole: SeamSignature.Hole?
	}

	/// The declaration's edges in the order its scope lists them: each property it instantiates, aliases or holds as a
	/// hole, then each fill it passes. A leaf has none. Every walk over declarations takes them in this order (a world's
	/// graph, `TypeFactsGraph`, and the mock worlds' table, `MockWorldsTable`), so their positions agree. Computed each time
	/// it is asked, and held by no one.
	var edges: [Edge] {
		guard key.leaf == .none else { return [] }
		var edges = [Edge]()
		// A mock root can list a property again, where a promoted scope receives one it instantiates, and the tree
		// generates only the first child listing it (`ScopeGenerator.siblingGraph`), so the declaration's edges hold only that one.
		// Each target's module ID, where the freeze gave one: through this record's slot where it is one of its map's own
		// records, one array read; otherwise, for a child that is one, by what builds it (`FrozenModuleDeclarations`).
		let table = scope.table
		let moduleDeclarations = table.moduleDeclarations
		let record = scope.identity
		let baseRecordIndex = baseRecordIndex
		let isBeneathFill = key.isFill || key.isBeneathFill
		func slotID(_ slot: Int) -> Int32 {
			baseRecordIndex < 0 ? -1 : moduleDeclarations.id(ofSlot: slot, ofRecord: baseRecordIndex)
		}
		func childID(_ slot: Int, child: Int32, propertyID: PropertyID, erasedToConcreteExistential: Bool, isFill: Bool) -> Int32 {
			if child < 0 {
				-1
			} else if baseRecordIndex >= 0 {
				moduleDeclarations.id(ofSlot: slot, ofRecord: baseRecordIndex)
			} else {
				moduleDeclarations.id(of: FrozenModuleDeclarations.Child(record: child, property: propertyID.raw, erasedToConcreteExistential: erasedToConcreteExistential, isFill: isFill))
			}
		}
		var listedProperties = Set<Property>()
		for (index, propertyToGenerate) in record.propertiesToGenerate.enumerated() where listedProperties.insert(propertyToGenerate.property).inserted {
			let target = switch propertyToGenerate {
			case let .instantiated(property, id, erasedToConcreteExistential, propertyID):
				TypeFactsDeclaration(
					scope: ConstructionScope(table: table, record: table[id]),
					property: property,
					propertyID: propertyID,
					erasedToConcreteExistential: erasedToConcreteExistential,
					isFill: false,
					isBeneathFill: isBeneathFill,
					moduleID: childID(index, child: table.baseRecordIndex(of: id), propertyID: propertyID, erasedToConcreteExistential: erasedToConcreteExistential, isFill: false),
					baseRecordIndex: table.baseRecordIndex(of: id),
				)
			case let .aliased(property, fulfillingProperty, erasedToConcreteExistential, onlyIfAvailable, _):
				TypeFactsDeclaration(leafOf: scope, property: property, at: index, erasedToConcreteExistential: erasedToConcreteExistential, aliasOf: fulfillingProperty, onlyIfAvailable: onlyIfAvailable, isBeneathFill: isBeneathFill, moduleID: slotID(index))
			case let .hole(property, erasedToConcreteExistential):
				TypeFactsDeclaration(leafOf: scope, property: property, at: index, erasedToConcreteExistential: erasedToConcreteExistential, aliasOf: nil, onlyIfAvailable: false, isBeneathFill: isBeneathFill, moduleID: slotID(index))
			}
			edges.append(Edge(target: target, entry: Int32(index), filledHole: nil))
		}
		let fillSlotOffset = record.propertiesToGenerate.count
		for case let (index, .fill(hole, id, fillContext)) in record.holeArguments.enumerated() {
			let child = table.baseRecordIndex(of: id)
			let target = TypeFactsDeclaration(
				scope: ConstructionScope(table: table, record: table[id]),
				property: hole.property,
				propertyID: fillContext.propertyID,
				erasedToConcreteExistential: hole.erasedToConcreteExistential,
				isFill: true,
				isBeneathFill: isBeneathFill,
				moduleID: childID(fillSlotOffset + index, child: child, propertyID: fillContext.propertyID, erasedToConcreteExistential: hole.erasedToConcreteExistential, isFill: true),
				baseRecordIndex: child,
			)
			edges.append(Edge(target: target, entry: Int32(index), filledHole: hole))
		}
		return edges
	}
}
