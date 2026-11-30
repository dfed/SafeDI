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

/// What each declaration of the mock worlds' shared graph needs imported itself for the type it builds as a mock builds it
/// (`TypeFactsImports.fulfillers(of:buildingMock:)`), none for an alias or a hole, which builds no type: each declaration's
/// own fulfillers, by ID, in one column over the graph's nodes, read once per module in one pass over its nodes. A clean
/// mock root's imports are its top graph's own declarations' and the union of these over the shared declarations beneath
/// each of its frontiers, as the union over its world built whole is (`TypeFactsImports.init(root:buildingMock:)`):
/// a declaration's fact is its own, the same whichever root reaches it, so no variant keys it.
///
/// It holds each declaration's own fulfillers once and no union beneath it, so it grows with the shared declarations and
/// what they need imported themselves, never with the depth beneath them or the roots that reach them. It is held with
/// the shared graph (`MockWorldsSharedGraph`), for one run's mock generation; the clean roots' imports and the names
/// oracle read it.
struct MockWorldsOwnImports: Sendable {
	/// - Parameter graph: The mock worlds' shared graph's declarations.
	init(graph: OrderedGraph<TypeFactsDeclaration>) {
		var interner = TypeFactsInterner<FulfillerImports.Fulfiller>()
		var offsets = [Int32(0)]
		var column = [Int32]()
		offsets.reserveCapacity(graph.nodes.count + 1)
		for declaration in graph.nodes {
			column.append(contentsOf: Self.fulfillers(of: declaration).sorted { $0.line < $1.line }.map { interner.id(of: $0) })
			offsets.append(Int32(column.count))
		}
		fulfillers = interner.values
		self.offsets = offsets
		self.column = column
	}

	/// The fulfillers the declaration at `node` of the shared graph needs imported itself.
	func fulfillers(ofNode node: Int32) -> some Sequence<FulfillerImports.Fulfiller> {
		column[Int(offsets[Int(node)])..<Int(offsets[Int(node) + 1])].lazy.map { fulfillers[Int($0)] }
	}

	/// How many fulfillers the column holds, a declaration's each once: what it grows with.
	var heldCount: Int {
		column.count
	}

	/// What a mock world's `declaration` needs imported itself for the type it builds as a mock builds it
	/// (`TypeFactsImports.fulfillers(of:buildingMock:)`): nothing for an alias or a hole, which builds no type. A clean root's
	/// own declarations read it too.
	static func fulfillers(of declaration: TypeFactsDeclaration) -> Set<FulfillerImports.Fulfiller> {
		switch declaration.key.leaf {
		case .none:
			TypeFactsImports.fulfillers(of: declaration, buildingMock: true)
		case .alias, .hole:
			[]
		}
	}

	/// What a call of the home that builds `declaration` needs imported in the calling file: the home is called on the type
	/// it builds (`Type.__safeDI_mock(…)`), so the module of that type where the property does not name it, but not the
	/// module that writes a hand-written mock the home calls, which only the home's own text names.
	static func callFulfillers(of declaration: TypeFactsDeclaration) -> Set<FulfillerImports.Fulfiller> {
		TypeFactsImports.fulfillers(of: declaration, buildingMock: false)
	}

	/// The module's fulfillers, interned in node order, each node's sorted by line.
	private let fulfillers: [FulfillerImports.Fulfiller]
	/// Where each node's fulfillers start in `column`, and, last, its count.
	private let offsets: [Int32]
	/// Each node's fulfillers' IDs, node after node.
	private let column: [Int32]
}
