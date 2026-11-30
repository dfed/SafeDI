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
	/// the first time a world calls it, but for one a row among them calls beneath it: its record with the rows it calls placed (`FrontierRowRecords`), resolved with the
	/// overrides its first parent hands its children as that world's walk resolves it, and what the row reads from above
	/// (`MockWorldsRows.Row`). The module's pass of rows lays them out (`TypeKeyBody.modulePassOfRows(_:)`) before any root
	/// is lowered.
	func prelaidRowInputs() -> [RowPrelayInput] {
		var candidates = [(row: Int32, input: RowPrelayInput)]()
		var isTaken = [Bool](repeating: false, count: rows.rows.count)
		for (index, world) in worlds.enumerated() {
			guard let names = world.names?.names else { continue }
			let sharedWorld = shared.worlds[index]
			var topGraph = sharedWorld.topGraph
			topGraph.mockRootNames = names
			let rowOfVariant = rows.rowOfVariantByWorld[index]
			var rowByVariant = [Int32?](repeating: nil, count: topGraph.variantCount)
			for call in sharedWorld.frontierCalls {
				rowByVariant[Int(call.frontierVariant)] = rowOfVariant.row(of: call.sharedVariant)
			}
			let frontier = FrontierRowRecords(rowByVariant: rowByVariant, rows: rows, mockRootNames: names)
			for call in sharedWorld.frontierCalls {
				guard case let .built(built)? = frontier.record(of: call.frontierVariant)?.record, let row = built.row, !isTaken[Int(row)] else { continue }
				isTaken[Int(row)] = true
				let declaration = topGraph.declaration(of: call.frontierVariant)
				let overrides = NodeRecords.mockOverridesOfChildren(of: topGraph.parents(of: declaration).first?.parent ?? topGraph.rootDeclaration, in: topGraph, slots: nil)
				let facts = rows.rows[Int(row)]
				candidates.append((row, RowPrelayInput(record: built.resolvingHandedToChildrenByPlacingBody(to: overrides), isInSendableFamily: facts.isInSendableFamily, reads: facts.reads)))
			}
		}
		// A row one world calls at its frontier that another's frontier row calls beneath it is laid out beneath that row
		// alone, never as a row of its own as well: whether the pass met it as its own row first or beneath the other would
		// follow the order of the worlds, which is their mocked types' names, and the pass lays the rows out otherwise for
		// each (`generate_laysOutRowsAlike_whenWorldsOrderedEitherWayCallRowAndRowBeneathIt`).
		var isBeneathCandidate = [Bool](repeating: false, count: rows.rows.count)
		for (row, _) in candidates {
			var pending = rows.rows[Int(row)].callees
			// A row with no record places none of its callees (`FrontierRowRecords`), so the walk stops there.
			while let callee = pending.popLast() {
				guard !isBeneathCandidate[Int(callee)], case .success = rows.rows[Int(callee)].content else { continue }
				isBeneathCandidate[Int(callee)] = true
				pending += rows.rows[Int(callee)].callees
			}
		}
		return candidates.compactMap { isBeneathCandidate[Int($0.row)] ? nil : $0.input }
	}
}
