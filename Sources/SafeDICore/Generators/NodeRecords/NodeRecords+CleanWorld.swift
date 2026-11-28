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

/// What a clean world's walk takes in place of a record at each variant of its frontier
/// (`NodeRecords.init(cleanWorld:frontierCalls:rows:rowOfVariant:outerDeclarations:)`): the record of the row the world
/// takes of the shared variant the variant's call lands on, whose overrides handed by its placing body the walk resolves
/// as it resolves every record's (`ValuePath.handedToChildrenByPlacingBody`). The row's record holds the row's children by
/// the rows it calls (`MockWorldsRows.Row.callees`), never a copy of them. It holds the module's rows by reference, and a
/// row ID per variant of the world's top graph, for as long as the walk that reads it.
struct FrontierRowRecords: Sendable {
	/// The row each variant of the top graph takes, `nil` for a variant of the world's own.
	let rowByVariant: [Int32?]
	let rows: MockWorldsRows

	/// The record and the types spelled `@escaping` of the row `variant` takes, or `nil` for a variant of the world's own.
	func record(of variant: VariantID) -> (record: PlaceRecord, escaping: Set<TypeDescription>)? {
		guard let rowID = rowByVariant[Int(variant)], case var .success(record) = rows.rows[Int(rowID)].content else { return nil }
		if case var .built(built) = record {
			built.row = rowID
			record = .built(built)
		}
		return (record, rows.rows[Int(rowID)].escaping)
	}
}

extension NodeRecords {
	/// The records of a clean mock world (`MockWorldSharingReport.World`): the records of `topGraph`, the world's top graph
	/// read with its root's complete names, made by the walk every world's records are made by, where each variant of its
	/// frontier takes the record of the row the world takes of the shared variant its call lands on
	/// (`FrontierRowRecords`) rather than making one. The whole-world passes run over the top graph, whose frontier
	/// declarations are leaves holding the rows of the shared subtree beneath them (`TypeFactsGraph.FrontierRows`).
	///
	/// - Parameters:
	///   - topGraph: The world's top graph (`MockWorldsSharedGraph.World.topGraph`), its `mockRootNames` the root's.
	///   - frontierCalls: The world's calls into the shared graph.
	///   - rows: The module's rows.
	///   - rowOfVariant: The row the world takes of each shared variant (`MockWorldsRows.rowOfVariantByWorld`).
	///   - outerDeclarations: What the mock root's body is declared inside, as its lowering hands its world built whole.
	init(cleanWorld topGraph: TypeFactsGraph, frontierCalls: [MockWorldsSharedGraph.FrontierCall], rows: MockWorldsRows, rowOfVariant: [Int32?], outerDeclarations: [Property]) throws {
		var rowByVariant = [Int32?](repeating: nil, count: topGraph.variantCount)
		for call in frontierCalls {
			rowByVariant[Int(call.frontierVariant)] = rowOfVariant[Int(call.sharedVariant)]
		}
		try self.init(world: topGraph, seamTree: nil, seamHoles: nil, outerDeclarations: outerDeclarations, declaredTypeNames: nil, frontierRows: FrontierRowRecords(rowByVariant: rowByVariant, rows: rows))
	}
}
