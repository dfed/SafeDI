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

/// The declarations the own-root trees of a module's seams share, made once per module before any component settles,
/// from the base map's records (`FrozenScopeMap`), which every pass's table overlays rather than freezes again, so a
/// declaration's key here is the key every pass's walk gives it (`TypeFactsDeclaration.Key`).
///
/// It is made only of the seams of components that may share a row (`SeamComponentPlan.mayShareOwnRootRows`), in plan
/// order, each component's seams in its order, over one table of their worlds (`MockWorldsTable`), whose shareable
/// declarations are those with no seam call, fill, hole, public mock call or cycle at or beneath them. A shared
/// declaration's ID is its position among them in the order the worlds' one walk first reaches them, never hash order;
/// every child of a shared declaration is shared too. It holds the declarations, and so their records, until the module's
/// seams are laid out.
struct SeamPreSettleTable: Sendable {
	/// - Parameters:
	///   - seamRoots: The root, in the base map's table, of each seam of a component that may share, in plan order.
	///   - mayShareByComponent: Whether each component, by its plan's index, may share a row.
	init(seamRoots: [(seamType: TypeDescription, root: ConstructionScope)], mayShareByComponent: [Bool]) {
		let table = MockWorldsTable(worlds: seamRoots.map { (mockedType: $0.seamType, root: $0.root) })
		var sharedIDByTableID = [Int32](repeating: -1, count: table.declarationCount)
		var tableIDs = [Int32]()
		for tableID in 0..<Int32(table.declarationCount) where table.isShareable(tableID) {
			sharedIDByTableID[Int(tableID)] = Int32(tableIDs.count)
			tableIDs.append(tableID)
		}
		var reachedFromOutside = [Bool](repeating: false, count: tableIDs.count)
		for tableID in 0..<Int32(table.declarationCount) where !table.isShareable(tableID) {
			for target in table.edges(of: tableID) where sharedIDByTableID[Int(target)] >= 0 {
				reachedFromOutside[Int(sharedIDByTableID[Int(target)])] = true
			}
		}
		declarations = tableIDs.map(table.declaration(ofID:))
		// A shareable declaration's children are shareable (what reaches an exclusion is excluded), so each edge has an ID.
		children = tableIDs.map { tableID in table.edges(of: tableID).map { Int(sharedIDByTableID[Int($0)]) } }
		self.reachedFromOutside = reachedFromOutside
		self.mayShareByComponent = mayShareByComponent
		var idByKey = [TypeFactsDeclaration.Key: Int]()
		for (id, declaration) in declarations.enumerated() {
			idByKey[declaration.key] = id
		}
		self.idByKey = idByKey
	}

	/// The shared declarations, by ID.
	let declarations: [TypeFactsDeclaration]
	/// Each shared declaration's children, by ID, in the order of its edges.
	let children: [[Int]]
	/// Whether some seam's tree reaches each shared declaration from one that is not shared.
	let reachedFromOutside: [Bool]
	/// Whether each component, by its plan's index, may share a row.
	let mayShareByComponent: [Bool]

	/// The ID of the shared declaration of `key`, or `nil` where none is shared.
	func id(of key: TypeFactsDeclaration.Key) -> Int? {
		idByKey[key]
	}

	private let idByKey: [TypeFactsDeclaration.Key: Int]
}

extension SeamPreSettleTable: SeamSharedDeclarations {
	var sharedDeclarationCount: Int {
		declarations.count
	}

	func sharedDeclaration(at id: Int) -> TypeFactsDeclaration {
		declarations[id]
	}

	func sharedChildren(ofDeclarationAt id: Int) -> [Int] {
		children[id]
	}

	func isReachedFromOutside(_ id: Int) -> Bool {
		reachedFromOutside[id]
	}
}
