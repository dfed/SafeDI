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

/// The module's IDs of what its worlds of type facts read, which mean one value in every world of the module, where a
/// world's own IDs (`TypeFactsWorldIDs`) mean one only in that world. Every ID but a declaration's is dense here, in the
/// order the module's worlds first give each value, worlds in the order the driver builds them: never hash order, and never
/// an order of identities. Labels, reads, types and properties are numbered in the module's tables (`TypeFactsModuleTables`), where
/// a world's ID of each is already the module's; module names and locations are found here by value. Declarations are
/// numbered at two sites alone: the freeze of a map's records (`FrozenModuleDeclarations`), and the tables' serial builder
/// for the rest (`DeclarationBuilder`); a world holds each node's (`TypeFactsGraph.moduleDeclarationIDs`). No ID
/// reaches output: what is ordered by one is ordered by value too.
///
/// It holds each module name and location once, for as long as the module's type facts live (`TypeFactsModuleSet`).
struct TypeFactsModuleIDs: Sendable {
	/// The name of each module ID.
	let moduleNames: [String]
	/// The location of each declaration location ID.
	let declarationLocations: [Dependency.DeclarationLocation]

	/// The serial builder of a module's IDs, which gives each world built in the driver's serial phase its module IDs.
	struct Builder {
		/// The module IDs of what `world` gives its own IDs, by its own IDs.
		mutating func moduleIDs(of world: TypeFactsGraph) -> TypeFactsWorldModuleIDs {
			TypeFactsWorldModuleIDs(
				// By text: a label the generator gave an ID and one held by value are one label where their texts are equal.
				modules: world.moduleNames.map { moduleNames.id(of: $0) },
				declarationLocations: world.declarationLocations.map { declarationLocations.id(of: $0) },
				declarations: world.moduleDeclarationIDs,
			)
		}

		/// The module's IDs, which give no more.
		func frozen() -> TypeFactsModuleIDs {
			TypeFactsModuleIDs(moduleNames: moduleNames.values, declarationLocations: declarationLocations.values)
		}

		private var moduleNames = TypeFactsInterner<String>()
		private var declarationLocations = TypeFactsInterner<Dependency.DeclarationLocation>()
	}
}

/// The module ID (`TypeFactsModuleIDs`) of each value and declaration a world gives an ID, by the world's ID: one map per
/// kind, as long as the world's own table of that kind.
struct TypeFactsWorldModuleIDs: Sendable {
	let modules: [Int32]
	let declarationLocations: [Int32]
	/// By the world's node index.
	let declarations: [Int32]
}

/// What a test sees of one world's module IDs: each label and each built declaration, with the world's own ID and the
/// module's. Made only where a test observes, never by the tool.
public struct TypeFactsModuleIDsObservation: Sendable {
	/// An ID a world gives a value of its own, beside the module's ID of the value.
	public struct IDs: Equatable, Sendable {
		public let world: Int32
		public let module: Int32
	}

	/// The root's type, as its declaration spells it.
	public let root: String
	/// The module ID of the root's declaration.
	public let rootModuleID: Int32
	/// Each label the world gives an ID, by its text.
	public let labels: [String: IDs]
	/// Each declaration that builds a property, by the property's label, in the world's node order.
	public let declarations: [(label: String, ids: IDs)]

	init(world: TypeFactsGraph, moduleIDs: TypeFactsWorldModuleIDs) {
		root = world.graph.nodes.first?.scope.instantiable.concreteInstantiable.asSource ?? ""
		rootModuleID = moduleIDs.declarations.first ?? -1
		var labels = [String: IDs]()
		// A world numbers its labels in the module's tables (`TypeFactsModuleTables`), so its ID of each is the module's.
		for label in world.labelIDs {
			labels[world.labelTexts[Int(label)]] = IDs(world: label, module: label)
		}
		self.labels = labels
		var declarations = [(label: String, ids: IDs)]()
		for (index, node) in world.graph.nodes.enumerated() {
			if let property = node.property, node.alias == nil {
				declarations.append((label: property.label, ids: IDs(world: Int32(index), module: moduleIDs.declarations[index])))
			}
		}
		self.declarations = declarations
	}

	/// Called with each world the driver builds, as it is built, when set: by the tests, never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (TypeFactsModuleIDsObservation) -> Void>?
}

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
