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

/// The order each declaration of a module's production worlds builds its children in, and the loops of builders among
/// them, once per declaration for the module: `SiblingOrder.order` reads only what each child is and what its subtree
/// receives from above, which the declarations beneath it settle alone wherever none of them is filled by a caller. So
/// the first world that reaches a declaration orders its children and hands the order here, and every later world, a
/// query's and a drawn graph's included, reads that order rather than sort again.
///
/// Not held: any order of a world that holds a fill, which reads what its caller hands it, or a place, where a child that
/// holds one starts after its siblings. Those stay the world's.
///
/// A row is a child's position per declared edge, in the record's order, so it holds no order of identities. It is filled
/// only in the driver's serial phase (`TypeFactsModuleSet.Builder`), and held as long as the module's columns are.
struct TypeFactsModuleOrders: Sendable {
	/// The order of the declaration of module ID `declaration` (`TypeFactsModuleIDs`), which builds `childCount`
	/// children, or `nil` where no world gave it.
	func order(of declaration: Int32, childCount: Int) -> SiblingOrder.Result? {
		let row = rowByDeclaration[declaration]
		guard row.start >= 0 else { return nil }
		var order = loopsByDeclaration[declaration] ?? SiblingOrder.Result(
			loopByChild: [Int](repeating: -1, count: childCount),
			reboundByChild: [[Int]](repeating: [], count: childCount),
		)
		// A child that lists what a sibling before it lists is never built, so a row can be shorter than the children are.
		order.orderedIndices = orderedChildren[Int(row.start)..<Int(row.start + row.count)].map(Int.init)
		return order
	}

	/// Holds `order` as the order of the declaration of module ID `declaration`, which the module holds none of yet.
	mutating func insert(_ order: SiblingOrder.Result, of declaration: Int32) {
		rowByDeclaration[declaration] = Row(start: Int32(orderedChildren.count), count: Int32(order.orderedIndices.count))
		orderedChildren.append(contentsOf: order.orderedIndices.map(Int32.init))
		elementCount += 2 + order.orderedIndices.count
		// Most declarations build no loop, whose rows would all say so.
		if order.loopByChild.contains(where: { $0 >= 0 }) {
			var loops = order
			loops.orderedIndices = []
			loopsByDeclaration[declaration] = loops
			elementCount += order.loopByChild.count + order.reboundByChild.reduce(0) { $0 + $1.count } + order.readOutsideTheirLoop.count
		}
	}

	/// The elements the module holds: each declaration's range, each child's place, and each loop's members.
	private(set) var elementCount = 0

	/// Where a declaration's children are in `orderedChildren`: a start of -1 where no world ordered them yet.
	private struct Row: Sendable {
		let start: Int32
		let count: Int32
	}

	private var rowByDeclaration = TypeFactsModuleDeclarationColumn(absent: Row(start: -1, count: 0))
	private var orderedChildren = [Int32]()
	/// For lookup only, never iterated.
	private var loopsByDeclaration = [Int32: SiblingOrder.Result]()
}

/// What a test sees of the order a production world builds a declaration's children in, the module's
/// (`TypeFactsModuleOrders`) or its own, beside the order it sorts them in itself.
public struct TypeFactsModuleOrdersObservation: Sendable {
	/// The type the declaration builds.
	public let type: String
	/// The children's labels in the order they are built, each loop of builders in brackets.
	public let order: [String]
	/// The same as the world sorts them itself, which the order must equal.
	public let sorted: [String]
	/// What each child makes again as a member of its loop, and the members read outside their loop, by the children's
	/// indexes.
	public let loopReads: [[Int]]
	/// The same as the world finds them itself, which the module's must equal.
	public let sortedLoopReads: [[Int]]

	/// Called with each order a production world takes, when set: by the tests, never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (TypeFactsModuleOrdersObservation) -> Void>?
}
