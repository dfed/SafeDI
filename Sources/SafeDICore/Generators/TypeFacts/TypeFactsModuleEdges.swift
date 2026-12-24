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

/// What a clean declaration (`TypeFactsCleanDeclarations`) is and how it builds its declared edges, once per declaration
/// and order of its children for the module, in one mode and one `holesArePlaces`: its kind and construction, and per
/// edge ordinal (the index in the edges the record declares, in its order, fills left out) the child's module declaration
/// ID, its build position among its siblings and the function the edge opens. A clean declaration's subtree follows only
/// its declared edges, so these are the same in every world that reaches it, but for the order: a child that holds a place
/// starts after its siblings, and which children hold one is the world's (`OrderedDeclaration`). What no module row holds:
/// the bindings before each edge and the loops of builders (the loops column), whether an edge is a call of a cycle and
/// the cycle identities (the cycles column), whether a child is a carrier, and each node's parents, which are the world's.
///
/// Filled on demand, only in the driver's serial phase, while a world is built (`TypeFactsGraph.servedEdgeRows`): the
/// first world that reaches a clean declaration the module holds no row of hands its rows as one run
/// (`TypeFactsEdgeRows`), which every later world that reaches one of them holds by reference, so a world built before
/// the set freezes reads them too. A row holds no ID order: its edges follow the record's order, which every world
/// shares.
///
/// A row's build positions are the first clean reacher's, over that world's fold of what each child's subtree receives.
/// Every later world's own row is compared with the module's where a test observes (`TypeFactsModuleEdgesObservation`).
///
/// Holds each row once for as long as the module's worlds live: the runs, and per declaration the run and row it is in.
struct TypeFactsModuleEdges: Sendable {
	/// One declared edge of a clean declaration, by its ordinal.
	struct Edge: Equatable, Sendable {
		/// The child's module declaration ID; in a world's own run (`TypeFactsWorldEdgeRows`), the child's node.
		let child: Int32
		/// The child's position in the order its parent builds its children.
		let buildPosition: Int32
		let opens: TypeFactsFunctionOpened
	}

	/// What the module holds a row by: a clean declaration, and the order it builds its children in where a place moved
	/// one. A world whose places move none reads the row of the order the declaration alone gives, and worlds whose places
	/// move the same children the same way share one row, so the module holds a row per order and never per world.
	struct OrderedDeclaration: Hashable, Sendable {
		/// The declaration's module declaration ID.
		let declaration: Int32
		/// Each edge's build position, by edge ordinal, where a child that holds a place moved one of them
		/// (`TypeFactsGraph.BuildOrder.inlinePositions`); empty where none did.
		let buildPositionsMovedByPlace: [Int32]
	}

	/// A clean declaration's row.
	struct Row: Equatable, Sendable {
		let kind: TypeFactsKind
		let construction: TypeFactsConstruction
		/// By edge ordinal.
		let edges: ArraySlice<Edge>
	}

	/// Where a row is: its run, by its index among the runs that hold it, and its index in the run.
	struct Address: Equatable, Sendable {
		let run: Int32
		let row: Int32
	}

	/// Where the module holds the row of `declaration` where its worlds' holes are places or not, or `nil` where it holds
	/// none yet.
	func address(of declaration: OrderedDeclaration, holesArePlaces: Bool) -> Address? {
		guard declaration.buildPositionsMovedByPlace.isEmpty else { return addressByDeclarationMovedByPlace[declaration] }
		let address = addressByDeclaration[holesArePlaces ? 1 : 0][declaration.declaration]
		guard address.run >= 0 else { return nil }
		return address
	}

	/// The run of rows at `run`, an index `address(of:holesArePlaces:)` gave.
	func rows(inRun run: Int32) -> TypeFactsEdgeRows {
		runs[Int(run)]
	}

	/// The row of `declaration`, or `nil` where the module holds none yet.
	func row(of declaration: OrderedDeclaration, holesArePlaces: Bool) -> Row? {
		address(of: declaration, holesArePlaces: holesArePlaces).map { runs[Int($0.run)].row(at: Int($0.row)) }
	}

	/// Holds `rows` as the rows of `declarations`, in order, none of which the module holds a row of yet, and returns the
	/// run's index.
	mutating func insert(_ rows: TypeFactsEdgeRows, of declarations: [OrderedDeclaration], holesArePlaces: Bool) -> Int32 {
		let run = Int32(runs.count)
		runs.append(rows)
		heldElementCount += rows.elementCount + 2 * declarations.count
		let column = holesArePlaces ? 1 : 0
		for (row, declaration) in declarations.enumerated() {
			let address = Address(run: run, row: Int32(row))
			if declaration.buildPositionsMovedByPlace.isEmpty {
				addressByDeclaration[column][declaration.declaration] = address
			} else {
				heldElementCount += declaration.buildPositionsMovedByPlace.count
				addressByDeclarationMovedByPlace[declaration] = address
			}
		}
		return run
	}

	/// The 32-bit elements the module holds: each run's (`TypeFactsEdgeRows.elementCount`), and each declaration's address
	/// and the build positions it is held by.
	var elementCount: Int {
		heldElementCount
	}

	/// Each declaration's address, by module declaration ID, a run of -1 for none: where holes are not places, then where
	/// they are.
	private var addressByDeclaration = [TypeFactsModuleDeclarationColumn(absent: Address(run: -1, row: -1)), TypeFactsModuleDeclarationColumn(absent: Address(run: -1, row: -1))]
	/// The address of each declaration's row in an order a place moved, which only a world whose holes are places has.
	private var addressByDeclarationMovedByPlace = [OrderedDeclaration: Address]()
	private var runs = [TypeFactsEdgeRows]()
	private var heldElementCount = 0
}

/// A run of rows of what declarations are and how they build their edges, held by reference (`TypeFactsModuleEdges`,
/// `TypeFactsWorldEdgeRows`): every world that reads a row of it holds the run, and none copies it. It lives as long as
/// the last world or module that holds it.
final class TypeFactsEdgeRows: Sendable {
	/// A row's kind and construction, and where its edges start in the run.
	struct Header: Sendable {
		let kind: TypeFactsKind
		let construction: TypeFactsConstruction
		let edgeStart: Int32
		let edgeCount: Int32
	}

	/// The rows of a run being made.
	struct Builder {
		/// Appends a row, and returns its index in the run.
		mutating func append(kind: TypeFactsKind, construction: TypeFactsConstruction, edges: [TypeFactsModuleEdges.Edge]) -> Int32 {
			headers.append(Header(kind: kind, construction: construction, edgeStart: Int32(self.edges.count), edgeCount: Int32(edges.count)))
			self.edges.append(contentsOf: edges)
			return Int32(headers.count - 1)
		}

		var isEmpty: Bool {
			headers.isEmpty
		}

		func built() -> TypeFactsEdgeRows {
			TypeFactsEdgeRows(headers: headers, edges: edges)
		}

		private var headers = [Header]()
		private var edges = [TypeFactsModuleEdges.Edge]()
	}

	private init(headers: [Header], edges: [TypeFactsModuleEdges.Edge]) {
		self.headers = headers
		self.edges = edges
	}

	let headers: [Header]
	let edges: [TypeFactsModuleEdges.Edge]

	func row(at index: Int) -> TypeFactsModuleEdges.Row {
		let header = headers[index]
		return TypeFactsModuleEdges.Row(kind: header.kind, construction: header.construction, edges: edges[Int(header.edgeStart)..<Int(header.edgeStart + header.edgeCount)])
	}

	/// The 32-bit elements the run holds: each row's kind and construction, and each edge's child, position and opened
	/// function.
	var elementCount: Int {
		2 * headers.count + 3 * edges.count
	}
}

/// What a test sees of the module's rows of clean declarations' edges (`TypeFactsModuleEdges`).
public struct TypeFactsModuleEdgesObservation: Sendable {
	public enum Comparison: Sendable {
		/// A later world's own row of a declaration the module holds a row of (`folded`), beside the row (`held`).
		case laterWorld
		/// The row a world hands the module (`held`), beside the same row where a walk of the declaration's subtree finds
		/// it clean, and nothing where the walk finds a world-bound declaration or edge beneath it (`folded`): only a clean
		/// declaration's row is the module's.
		case firstReacher
	}

	/// The declaration, as the world describes it.
	public let declaration: String
	public let comparison: Comparison
	/// The rows compared, as text: the kind and construction, then each edge's child, position and opened function.
	public let held: [String]
	public let folded: [String]

	/// Called with each comparison, when set: by the tests, never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (TypeFactsModuleEdgesObservation) -> Void>?
	/// Called with each row the module takes, as the first world to reach its declaration gives it, each child spelled by
	/// its declaration, so that two runs compare by value (`held` and `folded` are then the same): by the tests, never by
	/// the tool.
	@TaskLocal public static var heldObserver: TaskLocalFunction<@Sendable (TypeFactsModuleEdgesObservation) -> Void>?
}
