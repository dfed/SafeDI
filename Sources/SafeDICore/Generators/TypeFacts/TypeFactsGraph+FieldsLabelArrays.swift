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
	/// What `labelFolds(of:…)` finds of a world’s receives only if available, by label.
	struct LabelFolds {
		let onlyIfAvailableReceivesByLabel: [[Int32: [Int32]]]
		let formsReadFromAbove: ReadsFromAbove
	}

	/// The per-label folds of a world: the receives only if available each node’s subtree reads from above it, by label,
	/// and the forms of each label it reads only if available.
	static func labelFolds(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		frontiers: [FrontierRows?],
		bindings: [TypeFactsWorldBinding],
		bindingOffsets: [Int32],
		nodeProperties: [Int32],
		propertyFacts: TypeFactsPropertyFacts,
		ownOnlyIfAvailable: [[Int32]],
		madeAgain: MadeAgainEdges?,
		madeAgainByEdge: [[LoopTarget]],
		formInterner: TypeFactsInterner<OnlyIfAvailableForm>,
		ownFormsByNode: [[Int32]],
	) -> LabelFolds {
		let nodes = graph.nodes

		// The receives only if available each node's subtree reads from above it, by label: the property each receives, or
		// an alias only if available is fulfilled by. A node's bindings hide every receive of their labels, as they hide the
		// reads, so these are the receives a declaration answering a read of the label at an edge is read by.
		// Only a declaration of a receive's label answers a read of it, a binding or a child built at its edge, so a receive
		// of a label nothing in the world declares is asked about nowhere: folding it, it climbed to the root and every row
		// on its way held it, which grew with the world's declarations times its receives.
		// By the module's label ID: as many entries as the world declares labels.
		var labelIsDeclared = Set<Int32>()
		for binding in bindings {
			labelIsDeclared.insert(binding.label)
		}
		for property in nodeProperties where property >= 0 {
			labelIsDeclared.insert(propertyFacts.labels[Int(property)])
		}
		// The fold's columns are the receives it folds alone, numbered densely, each label's in one range, so a binding hides
		// its label's range a word at a time: hiding every property of the label made each binding insert every property
		// the module declares under it, and hiding each of the label's columns grew with the bindings times the types whose
		// receives share the label. A world with no such receive folds nothing.
		var receivesByFoldedLabel = [Int32: [Int32]]()
		var foldedLabels = [Int32]()
		var isFolded = Set<Int32>()
		for receives in ownOnlyIfAvailable {
			for property in receives where !isFolded.contains(property) {
				let label = propertyFacts.labels[Int(property)]
				guard labelIsDeclared.contains(label) else { continue }
				isFolded.insert(property)
				if receivesByFoldedLabel[label] == nil {
					foldedLabels.append(label)
				}
				receivesByFoldedLabel[label, default: []].append(property)
			}
		}
		var columnByReceive = [Int32: Int32]()
		var receiveByColumn = [Int32]()
		var columnsByLabel = [Int32: Range<Int32>]()
		for label in foldedLabels {
			let start = Int32(receiveByColumn.count)
			for property in receivesByFoldedLabel[label] ?? [] {
				columnByReceive[property] = Int32(receiveByColumn.count)
				receiveByColumn.append(property)
			}
			columnsByLabel[label] = start..<Int32(receiveByColumn.count)
		}
		let ownColumns = ownOnlyIfAvailable.map { receives in
			receives.compactMap { columnByReceive[$0] }
		}
		let onlyIfAvailableReceivesByLabel: [[Int32: [Int32]]]
		if receiveByColumn.isEmpty {
			onlyIfAvailableReceivesByLabel = [[Int32: [Int32]]](repeating: [:], count: graph.nodes.count)
		} else {
			var hiddenWords = 0
			let onlyIfAvailableReceives = ReadsFromAbove(
				graph: graph,
				own: BitRows(rowCount: nodes.count, columnCount: receiveByColumn.count) { index, insert in
					ownColumns[index].forEach(insert)
				},
				hidden: BitRows.ofRanges(rowCount: nodes.count, columnCount: receiveByColumn.count, rangesOfRow: { index, insert in
					for binding in bindings[Int(bindingOffsets[index])..<Int(bindingOffsets[index + 1])] {
						if let range = columnsByLabel[Int32(binding.label)] {
							insert(range)
							hiddenWords += BitRows.words(spannedBy: range).count
						}
					}
				}),
				// A member binds each label it rebinds at the top of its body, which hides the receives beneath it from the
				// declarations above the parent's edge whose set it makes again.
				hiddenAtEdge: madeAgain == nil ? nil : BitRows.ofRanges(rowCount: graph.edgeCount, columnCount: receiveByColumn.count, rangesOfRow: { edge, insert in
					for target in madeAgainByEdge[edge] {
						if let range = columnsByLabel[Int32(target.label)] {
							insert(range)
							hiddenWords += BitRows.words(spannedBy: range).count
						}
					}
				}),
			)
			GenerationWork.record(hiddenWords, by: .hidingOnlyIfAvailableReceives)
			onlyIfAvailableReceivesByLabel = graph.nodes.indices.map { index in
				var receivesByLabel = [Int32: [Int32]]()
				onlyIfAvailableReceives.rows.forEachColumn(inRow: index) { column, _ in
					let property = receiveByColumn[Int(column)]
					receivesByLabel[propertyFacts.labels[Int(property)], default: []].append(property)
				}
				return receivesByLabel
			}
		}
		// The forms of each label each node's subtree reads only if available from above it, the reads its variants'
		// parameters serve, folded as the reads are.
		// By the module's label ID: as many entries as the world reads labels only if available.
		var formsByLabel = [Int32: [Int32]]()
		for (id, form) in formInterner.values.enumerated() {
			formsByLabel[form.label, default: []].append(Int32(id))
		}
		let formsReadFromAbove = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: nodes.count, columnCount: formInterner.values.count) { index, insert in
				ownFormsByNode[index].forEach(insert)
			},
			hidden: BitRows(rowCount: nodes.count, columnCount: formInterner.values.count) { index, insert in
				for binding in bindings[Int(bindingOffsets[index])..<Int(bindingOffsets[index + 1])] where frontiers[index] == nil {
					formsByLabel[binding.label]?.forEach(insert)
				}
			},
		)
		return LabelFolds(onlyIfAvailableReceivesByLabel: onlyIfAvailableReceivesByLabel, formsReadFromAbove: formsReadFromAbove)
	}
}
