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

extension MockWorldsSharing {
	/// The rows the clean worlds call at their frontiers, in the order of `worlds` and each world's frontier calls, each
	/// the first time a world calls it: its record with the rows it calls placed, as the module expanded it once
	/// (`MockWorldsExpandedRows`), resolved with the overrides its first parent hands its children as that world's walk
	/// resolves it, and what the row reads from above (`MockWorldsRows.Row`). The module's pass of rows lays them out
	/// (`TypeKeyBody.modulePassOfRows(_:)`) before any root is lowered.
	func prelaidRowInputs() -> [RowPrelayInput] {
		var inputs = [RowPrelayInput]()
		var isTaken = [Bool](repeating: false, count: rows.rows.count)
		for (index, world) in worlds.enumerated() {
			guard let names = world.names?.names else { continue }
			let sharedWorld = shared.standInWorld(ofWorld: index)
			var topGraph = sharedWorld.topGraph
			topGraph.mockRootNames = names
			// Each frontier call asks the overrides its parent hands it, whose answer reads a chain of parents: folded once
			// for the top graph, as the walk folds its own copy, rather than walked again for each call.
			topGraph.answerOverridesLocalParentChains()
			let rowOfVariant = rows.rowOfVariantByWorld[index]
			for call in sharedWorld.frontierCalls {
				guard let rowID = rowOfVariant.row(of: call.sharedVariant), case let .built(built)? = expandedRows.rowsByID[rowID]?.record, let row = built.row, !isTaken[Int(row)] else { continue }
				isTaken[Int(row)] = true
				let declaration = topGraph.declaration(of: call.frontierVariant)
				let overrides = NodeRecords.mockOverridesOfChildren(of: topGraph.parents(of: declaration).first?.parent ?? topGraph.rootDeclaration, in: topGraph, slots: nil)
				let facts = rows.rows[Int(row)]
				inputs.append(RowPrelayInput(row: row, record: built.resolvingHandedToChildrenByPlacingBody(to: overrides), isInSendableFamily: facts.isInSendableFamily, reads: facts.reads))
			}
		}
		return inputs
	}
}
