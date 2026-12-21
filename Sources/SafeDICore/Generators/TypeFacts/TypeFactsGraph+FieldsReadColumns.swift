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
		let readColumn: [Int32]
		let readOffsets: [Int32]
		let labelColumn: [Int32]
		let labelOffsets: [Int32]

		/// What `node`'s subtree reads from above, in increasing read ID, as `TypeFactsGraph.readRow(ofNode:)` reads it.
		func readRow(ofNode node: Int) -> ArraySlice<Int32> {
			readColumn[Int(readOffsets[node])..<Int(readOffsets[node + 1])]
		}
	}

	/// The reads each node’s subtree reads from above it as one column, and the labels they ask about, each once per node.
	static func readAndLabelColumns(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		reads: BitRows,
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
		return ReadAndLabelColumns(readColumn: readColumn, readOffsets: readOffsets, labelColumn: labelColumn, labelOffsets: labelOffsets)
	}
}
