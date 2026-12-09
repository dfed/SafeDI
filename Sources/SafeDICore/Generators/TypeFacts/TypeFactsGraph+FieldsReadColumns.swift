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

extension TypeFactsGraph {
	/// What `readAndLabelColumns(of:…)` lays out of a world’s reads.
	struct ReadAndLabelColumns {
		let reads: TypeFactsWorldReads
		let readColumn: [Int32]
		let readOffsets: [Int32]
		let labelColumn: [Int32]
		let labelOffsets: [Int32]

		/// What `node`'s subtree reads from above, in increasing read ID, as `TypeFactsGraph.readRow(ofNode:)` reads it.
		func readRow(ofNode node: Int) -> ArraySlice<Int32> {
			reads.servedRow(ofNode: node)?[...] ?? readColumn[Int(readOffsets[node])..<Int(readOffsets[node + 1])]
		}
	}

	/// The reads each node’s subtree reads from above it as one column, and the labels they ask about, each once per node:
	/// an empty run for a node the module serves, whose rows the module holds (`TypeFactsWorldReads`).
	static func readAndLabelColumns(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		reads: TypeFactsWorldReads,
		readTable: TypeFactsSharedValues<Read>,
	) -> ReadAndLabelColumns {
		var readColumn = [Int32]()
		var readOffsets = [Int32]()
		var labelColumn = [Int32]()
		var labelOffsets = [Int32]()
		// The last node each label was listed for, by the module's label ID: as many entries as the world reads labels.
		var labelSeen = [Int32: Int32]()
		for index in graph.nodes.indices {
			readOffsets.append(Int32(readColumn.count))
			labelOffsets.append(Int32(labelColumn.count))
			guard !reads.isServed(index) else { continue }
			reads.forEachColumn(inRow: index) { read, _ in
				readColumn.append(read)
				let label = readTable[Int(read)].label
				if label >= 0, labelSeen[label] != Int32(index) {
					labelSeen[label] = Int32(index)
					labelColumn.append(label)
				}
			}
		}
		readOffsets.append(Int32(readColumn.count))
		labelOffsets.append(Int32(labelColumn.count))
		return ReadAndLabelColumns(reads: reads, readColumn: readColumn, readOffsets: readOffsets, labelColumn: labelColumn, labelOffsets: labelOffsets)
	}

	/// The module's rows a world built over the module's tables reads rather than folds: each clean node off every cycle
	/// that an earlier world handed the module a row of (`TypeFactsModuleReads`), or `nil` where it serves none. A world
	/// with a loop of builders folds every node.
	static func servedReadRows(of graph: OrderedGraph<TypeFactsDeclaration>, isCleanNode: [Bool], moduleDeclarationIDs: [Int32], hasLoop: Bool, forMockGeneration: Bool, ids: TypeFactsWorldIDs) -> ServedReadRows? {
		guard !hasLoop else { return nil }
		var rowByNode = [Int32](repeating: -1, count: graph.nodes.count)
		var servesANode = false
		for index in graph.nodes.indices where isCleanNode[index] && !graph.isOnCycle(index) {
			if let row = ids.servedReadRow(of: moduleDeclarationIDs[index], forMockGeneration: forMockGeneration) {
				rowByNode[index] = row
				servesANode = true
			}
		}
		return servesANode ? ids.servedReadRows(rowByNode: rowByNode, forMockGeneration: forMockGeneration) : nil
	}

	/// The oracle of served rows, under a test (`TypeFactsModuleReadsObservation.observer`): compares each node's reads in
	/// `reads`, the module's row of a served node and the world's own fold of any other, with `unserved`, a fold of every
	/// node. It reports each served node's row, as the module did when a later world folded it, and any other node's that
	/// differs; and each served node's labels, which `labelRow(ofNode:)` reads from the module, beside those of the fold's
	/// row, each once in read order.
	static func compareServedReads(_ reads: TypeFactsWorldReads, with unserved: ReadsFromAbove, of graph: OrderedGraph<TypeFactsDeclaration>, readValues: [Read], labelValues: [String]) {
		guard let observer = TypeFactsModuleReadsObservation.observer else { return }
		for index in graph.nodes.indices {
			let held = reads.reads(of: index)
			let folded = unserved.reads(of: index)
			guard reads.isServed(index) || held != folded else { continue }
			observer(TypeFactsModuleReadsObservation(
				declaration: description(ofNode: index, in: graph),
				row: TypeFactsModuleReads.Row.reads.name,
				held: TypeFactsModuleReads.descriptions(ofReads: held, readValues: readValues, labelValues: labelValues),
				folded: TypeFactsModuleReads.descriptions(ofReads: folded, readValues: readValues, labelValues: labelValues),
			))
			if let servedLabels = reads.servedLabelRow(ofNode: index) {
				var foldedLabels = [Int32]()
				for read in folded where readValues[Int(read)].label >= 0 && !foldedLabels.contains(readValues[Int(read)].label) {
					foldedLabels.append(readValues[Int(read)].label)
				}
				observer(TypeFactsModuleReadsObservation(
					declaration: description(ofNode: index, in: graph),
					row: "labels",
					held: servedLabels.map { labelValues[Int($0)] },
					folded: foldedLabels.map { labelValues[Int($0)] },
				))
			}
		}
	}
}
