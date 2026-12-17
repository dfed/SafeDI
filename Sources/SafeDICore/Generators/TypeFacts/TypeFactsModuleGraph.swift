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

/// The edges each declaration of a module's worlds declares, once per declaration for the module, in one mode: the
/// children its record builds, by the module's declaration IDs (`TypeFactsModuleIDs`), in the order the record lists
/// them. A declaration's declared edges are its record's, so every world that reaches it, as its root or beneath one,
/// finds the same; a fill edge is the caller's and is left out. The first world to reach a declaration hands its edges
/// here; a later world's edges of it, and a type's edges as a world's root against its edges as another world's
/// child, are compared with them where a test observes.
///
/// Built only in the driver's serial phase (`TypeFactsModuleSet.Builder`), in the order it builds worlds: each
/// declaration's edges are appended the first time a world reaches it, and found by its ID, never in an order of
/// identities.
struct TypeFactsModuleGraph: Sendable {
	/// The edges of module declaration `declaration`, by module declaration ID, in its record's order.
	func edges(from declaration: Int32) -> ArraySlice<Int32> {
		let range = edgeRangeByDeclaration[declaration]
		return edgeTargets[Int(range.start)..<Int(range.start + range.count)]
	}

	/// Takes the declared edges of `world`'s declarations, which `moduleIDs` gives the module's IDs of.
	mutating func take(edgesOf world: TypeFactsGraph, moduleIDs: TypeFactsWorldModuleIDs) {
		let observer = TypeFactsModuleGraphObservation.observer
		for index in world.graph.nodes.indices {
			let declaration = moduleIDs.declarations[index]
			var edges = [Int32]()
			for edge in world.graph.edgeIndices(from: index) where !world.edgeFacts[edge].isFill {
				edges.append(moduleIDs.declarations[Int(world.graph.edgeTargets[edge])])
			}
			if observer != nil, descriptionByDeclaration[declaration] == nil {
				descriptionByDeclaration[declaration] = world.description(ofNode: index)
			}
			if edgeRangeByDeclaration[declaration].start < 0 {
				edgeRangeByDeclaration[declaration] = EdgeRange(start: Int32(edgeTargets.count), count: Int32(edges.count))
				edgeTargets.append(contentsOf: edges)
				heldDeclarationCount += 1
			} else if let observer {
				observer(TypeFactsModuleGraphObservation(
					declaration: world.description(ofNode: index),
					comparison: .laterWorld,
					held: self.edges(from: declaration).map(description(of:)),
					taken: edges.map(description(of:)),
				))
			}
			let node = world.graph.nodes[index]
			guard let observer, node.key.leaf == .none, !node.key.isFill else { continue }
			// A type built as a world's root and as another declaration's child, whose records are apart: a child that
			// declares edges, which a seam built as another world's leaf does not.
			let type = node.scope.instantiable.concreteInstantiable
			if node.key.property < 0 {
				rootDeclarationByType[type] = declaration
			} else if !edges.isEmpty {
				nonRootDeclarationByType[type] = nonRootDeclarationByType[type] ?? declaration
			}
			if let root = rootDeclarationByType[type], let nonRoot = nonRootDeclarationByType[type], !comparedTypes.contains(type) {
				comparedTypes.insert(type)
				observer(TypeFactsModuleGraphObservation(
					declaration: descriptionByDeclaration[nonRoot] ?? "",
					comparison: .rootAgainstChild,
					held: self.edges(from: root).map(description(of:)),
					taken: self.edges(from: nonRoot).map(description(of:)),
				))
			}
		}
	}

	/// The 32-bit elements the module holds: each declaration's range and each edge's target.
	var elementCount: Int {
		2 * heldDeclarationCount + edgeTargets.count
	}

	private func description(of declaration: Int32) -> String {
		descriptionByDeclaration[declaration] ?? ""
	}

	/// Where a declaration's edges are in `edgeTargets`: a start of -1 for a declaration no world reached yet.
	private struct EdgeRange: Sendable {
		let start: Int32
		let count: Int32
	}

	private var edgeRangeByDeclaration = TypeFactsModuleDeclarationColumn(absent: EdgeRange(start: -1, count: 0))
	private var edgeTargets = [Int32]()
	private var heldDeclarationCount = 0
	/// For an observer alone: each declaration as the world that first gave it describes it, and the types met as a
	/// world's root and as a child.
	private var descriptionByDeclaration = [Int32: String]()
	private var rootDeclarationByType = [TypeDescription: Int32]()
	private var nonRootDeclarationByType = [TypeDescription: Int32]()
	private var comparedTypes = Set<TypeDescription>()
}

/// What a clean declaration (`TypeFactsCleanDeclarations`) is and how it builds its declared edges, once per declaration
/// for the module, in one mode and one `holesArePlaces`: its kind and construction, and per edge ordinal (the index in
/// `TypeFactsModuleGraph.edges(from:)`, the declared edges in record order, fills left out) the child's module
/// declaration ID, its build position among its siblings and the function the edge opens. A clean declaration's subtree
/// follows only its declared edges, so these are the same in every world that reaches it. What no module row holds: the
/// bindings before each edge and the loops of builders (the loops column), whether an edge is a call of a cycle and the
/// cycle identities (the cycles column), whether a child is a carrier (a world that holds a place is never clean there),
/// and each node's parents, which are the world's.
///
/// Filled on demand, only in the driver's serial phase, while a world is built (`TypeFactsGraph.servedEdgeRows`): the
/// first world that reaches a clean declaration the module holds no row of hands its rows as one run
/// (`TypeFactsEdgeRows`), which every later world that reaches one of them holds by reference, so a world built before
/// the set freezes reads them too. A row holds no ID order: its edges follow the record's order, which every world
/// shares.
///
/// A marked seam: a row's build positions are the first clean reacher's sibling order (`SiblingOrder.order`, over that
/// world's own property IDs and its fold of what each child's subtree receives), not an order the module derives itself.
/// Every later world's own order is compared with it where a test observes (`TypeFactsModuleEdgesObservation`). The seam
/// is removed once the module serves what each clean subtree receives (step 2's served receives) by the module's property
/// IDs (row 25), from which the module orders the siblings itself.
///
/// Holds each row once for as long as the module's worlds live: the runs, and per declaration the run and row it is in.
struct TypeFactsModuleEdges: Sendable {
	/// One declared edge of a clean declaration, by its ordinal.
	struct Edge: Equatable, Sendable {
		/// The child's module declaration ID; in a world's own run (`TypeFactsWorldEdgeRows`), the child's node.
		let child: Int32
		/// The child's position in the order its parent builds its children where none of them starts last for a place it
		/// holds. Which of them do is the world's (`TypeFactsEdgeFlags.buildPosition`).
		let inlinePosition: Int32
		let opens: TypeFactsFunctionOpened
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

	/// Where the module holds the row of module declaration `declaration` where its worlds' holes are places or not, or
	/// `nil` where it holds none yet.
	func address(of declaration: Int32, holesArePlaces: Bool) -> Address? {
		let address = addressByDeclaration[holesArePlaces ? 1 : 0][declaration]
		guard address.run >= 0 else { return nil }
		return address
	}

	/// The run of rows at `run`, an index `address(of:holesArePlaces:)` gave.
	func rows(inRun run: Int32) -> TypeFactsEdgeRows {
		runs[Int(run)]
	}

	/// The row of module declaration `declaration`, or `nil` where the module holds none yet.
	func row(of declaration: Int32, holesArePlaces: Bool) -> Row? {
		address(of: declaration, holesArePlaces: holesArePlaces).map { runs[Int($0.run)].row(at: Int($0.row)) }
	}

	/// Holds `rows` as the rows of `declarations`, in order, none of which the module holds a row of yet, and returns the
	/// run's index.
	mutating func insert(_ rows: TypeFactsEdgeRows, of declarations: [Int32], holesArePlaces: Bool) -> Int32 {
		let run = Int32(runs.count)
		runs.append(rows)
		heldElementCount += rows.elementCount + 2 * declarations.count
		let column = holesArePlaces ? 1 : 0
		for (row, declaration) in declarations.enumerated() {
			addressByDeclaration[column][declaration] = Address(run: run, row: Int32(row))
		}
		return run
	}

	/// The 32-bit elements the module holds: each run's (`TypeFactsEdgeRows.elementCount`) and each declaration's address.
	var elementCount: Int {
		heldElementCount
	}

	/// Each declaration's address, by module declaration ID, a run of -1 for none: where holes are not places, then where
	/// they are.
	private var addressByDeclaration = [TypeFactsModuleDeclarationColumn(absent: Address(run: -1, row: -1)), TypeFactsModuleDeclarationColumn(absent: Address(run: -1, row: -1))]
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

/// What a test sees of the module's edges: a declaration's edges as the module holds them, beside those a later world
/// gives it, or a type's edges as a world's root beside its edges as another world's child; each pair must be equal.
public struct TypeFactsModuleGraphObservation: Sendable {
	public enum Comparison: Sendable {
		/// A later world's edges of a declaration the module holds.
		case laterWorld
		/// A type's edges as a world's root (`held`) and as a child (`taken`).
		case rootAgainstChild
	}

	/// The declaration, as a world describes it.
	public let declaration: String
	public let comparison: Comparison
	/// The edges' targets, as the worlds describe them.
	public let held: [String]
	public let taken: [String]

	/// Called with each comparison, when set: by the tests, never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (TypeFactsModuleGraphObservation) -> Void>?
}
