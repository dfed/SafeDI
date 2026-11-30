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

/// What the module's type facts hold once per declaration for every world of one mode, rather than once per world:
/// filled in the driver's serial phase as worlds are built (`TypeFactsModuleSet.Builder`), by the module's IDs
/// (`TypeFactsModuleIDs`), and handed to each world's build.
struct TypeFactsModuleColumns: Sendable {
	/// The rows of what clean declarations read and receive from above.
	var reads = TypeFactsModuleReads()
	/// The edges each declaration declares.
	var graph = TypeFactsModuleGraph()

	/// The columns as text, by the module's IDs, for an observer alone: each declaration's edges, then each read.
	var layout: [String] {
		(0..<Int32(graph.declarationCount)).map { declaration in
			"\(declaration) \(graph.description(of: declaration)): \(graph.edges(from: declaration).map(String.init).joined(separator: " "))"
		} + (0..<Int32(reads.readTable.values.count)).map { read in
			"read \(read): \(reads.description(of: read, in: .reads))"
		}
	}
}

/// What a test sees of a mode's module columns when the driver's set freezes: their layout by the module's IDs, which
/// must not follow the order the module declares its roots in.
public struct TypeFactsModuleColumnsObservation: Sendable {
	public let forMockGeneration: Bool
	public let layout: [String]

	/// Called with each mode's columns as the set freezes, when set: by the tests, never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (TypeFactsModuleColumnsObservation) -> Void>?
}

/// A mode's module columns once the driver builds no more worlds (`TypeFactsModuleSet.Builder.frozen()`): only lets, so
/// every world of the mode reads one instance without a lock. Each world of the module's set holds a reference to it
/// (`TypeFactsGraph.moduleColumns`), attached when the set freezes, never while the columns still grow, so no world
/// copies them. It holds each clean declaration's rows once, as many elements as `TypeFactsModuleReads.elementCount`
/// counts, and each declaration's edges once, as many as `TypeFactsModuleGraph.elementCount` counts, and lives as long as the last world of the set that holds it: the module's run.
final class TypeFactsFrozenModuleColumns: Sendable {
	init(_ columns: TypeFactsModuleColumns) {
		reads = columns.reads
		graph = columns.graph
	}

	let reads: TypeFactsModuleReads
	let graph: TypeFactsModuleGraph
}
