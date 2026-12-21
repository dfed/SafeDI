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

/// The module's IDs of what its worlds of type facts read, which mean one value in every world of the module. Labels,
/// reads, types and properties are numbered in the module's tables (`TypeFactsModuleTables`), where a world's ID of each is
/// already the module's. Declarations are numbered at two sites alone: the freeze of a map's records
/// (`FrozenModuleDeclarations`), and the tables' serial builder for the rest (`DeclarationBuilder`); a world holds each
/// node’s (`TypeFactsWorldIDs.moduleDeclarationIDs(of:)`). They are dense, in the order the module's worlds first give each value,
/// worlds in the order the driver builds them: never hash order, and never an order of identities. No ID reaches output:
/// what is ordered by one is ordered by value too.
enum TypeFactsModuleIDs {}

/// A value per module declaration ID, `absent` for an ID given none: the freeze's IDs, 0 and up, in one set of pages, and
/// the serial builder's, -2 and down, in another (`TypeFactsModuleIDs`), each a page of `pageSize` values made where an ID
/// in it is first set, once the column holds more than `sparseLimit` values, and by ID before that. A freeze's IDs are
/// dense over its map's declarations, which the module's worlds mostly reach, and the builder's over what they add; a
/// store a seam's own root makes alone (`seamRootFromFacts`) sets a few IDs anywhere among the freeze's, and holds them by
/// ID, or makes only their pages, rather than a value for every ID below them.
struct TypeFactsModuleDeclarationColumn<Element: Sendable>: Sendable {
	init(absent: Element) {
		self.absent = absent
	}

	subscript(declaration: Int32) -> Element {
		get {
			guard isPaged else { return sparseValues[declaration] ?? absent }
			let (column, page, index) = Self.position(of: declaration)
			return page < pages[column].count && !pages[column][page].isEmpty ? pages[column][page][index] : absent
		}
		set {
			guard isPaged else {
				sparseValues[declaration] = newValue
				if sparseValues.count > Self.sparseLimit {
					// Set in turn, each to its own page, so the order the dictionary gives them in decides nothing.
					isPaged = true
					for (sparseDeclaration, value) in sparseValues {
						setPaged(value, of: sparseDeclaration)
					}
					sparseValues = [:]
				}
				return
			}
			setPaged(newValue, of: declaration)
		}
	}

	private mutating func setPaged(_ value: Element, of declaration: Int32) {
		let (column, page, index) = Self.position(of: declaration)
		if page >= pages[column].count {
			pages[column].append(contentsOf: repeatElement([], count: page + 1 - pages[column].count))
		}
		if pages[column][page].isEmpty {
			pages[column][page] = Array(repeating: absent, count: Self.pageSize)
		}
		pages[column][page][index] = value
	}

	/// How many IDs a column holds by ID before it makes pages: a seam's own root's store sets a few, and a page costs
	/// `pageSize` values to make.
	private static var sparseLimit: Int {
		64
	}

	private static var pageSize: Int {
		256
	}

	private static func position(of declaration: Int32) -> (column: Int, page: Int, index: Int) {
		let (column, offset) = declaration >= 0 ? (0, Int(declaration)) : (1, Int(-2 - declaration))
		return (column, offset / pageSize, offset % pageSize)
	}

	private let absent: Element
	private var isPaged = false
	private var sparseValues = [Int32: Element]()
	private var pages: [[[Element]]] = [[], []]
}
