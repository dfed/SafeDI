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
	/// What `readColumns(of:…)` finds of the reads a world’s nodes make and hide.
	struct ReadColumns {
		let formInterner: TypeFactsInterner<OnlyIfAvailableForm>
		let ownFormsByNode: [[Int32]]
		let own: BitRows
		let hidden: BitRows
		let hiddenAtEdge: BitRows
		let madeAgain: MadeAgainEdges?
		/// The columns of a fold of every node, the served ones too, by the IDs the tables already hold: made only where a
		/// test watches the module's rows (`TypeFactsModuleReadsObservation.observer`) and the world serves a node, for the
		/// oracle that compares each served row with the world's own fold of it.
		let unserved: Unserved?
		/// What each public mock of another module built inline binds of its places' builders, by node and label ID
		/// (`TypeFactsInlinePlaceBuilderReads.answersByBinder`): empty where the world reads no builder from above.
		let inlinePlaceBuilderAnswersByBinder: [Int32: [Int32: Bool]]

		struct Unserved {
			let own: BitRows
			let hidden: BitRows
			let hiddenAtEdge: BitRows
		}
	}

	/// The reads each node of a world makes itself and those it hides, at a node and at a fill’s edge, the forms its own
	/// receives only if available declare, and the edges its loops of builders make again. A node `served` serves gives its
	/// reads no ID: its subtree's reads are the module's row, which the fold takes (`ReadsFromAbove.init(…served:)`). A place
	/// `inlinePlaceBuilderReads` names reads its builder from above too, which each public mock it names hides.
	static func readColumns(
		of walk: TypeFactsWalk,
		forMockGeneration: Bool,
		bindings: [TypeFactsWorldBinding],
		bindingOffsets: [Int32],
		fills: [TypeFactsFill],
		fillFields: [TypeFactsFillField],
		hasLoop: Bool,
		madeAgainByEdge: [[LoopTarget]],
		served: ServedReadRows?,
		inlinePlaceBuilderReads: TypeFactsInlinePlaceBuilderReads? = nil,
		ids: inout TypeFactsWorldIDs,
		recordFacts recordFactsByRecord: inout TypeFactsRecordFacts.ByRecord,
	) -> ReadColumns {
		let graph = walk.graph
		let nodes = graph.nodes
		let frontiers = walk.frontiers
		// What each record of the world gives its facts, made once per record (`TypeFactsRecordFacts`).
		func recordFacts(of scope: ConstructionScope) -> TypeFactsRecordFacts {
			recordFactsByRecord.facts(of: scope)
		}

		// The reads each node makes itself, and those it hides: each read of a label it binds. A world numbers its reads in
		// the tables its module's worlds share (`TypeFactsModuleTables`).
		// The forms each node's own receives only if available declare, by label and kind, as columns of their own.
		var formInterner = TypeFactsInterner<OnlyIfAvailableForm>()
		var ownFormsByNode = [[Int32]]()
		let foldsServedNodesAgain = served != nil && TypeFactsModuleReadsObservation.observer != nil
		var ownReadsOfServedNodes = [Int: [Read]]()
		let ownReadsByNode = zip(nodes, frontiers).enumerated().map { index, nodeAndFrontier in
			let (node, frontier) = nodeAndFrontier
			if let frontier {
				ownFormsByNode.append(frontier.formsRead.map { formInterner.id(of: OnlyIfAvailableForm(label: ids.id(ofLabel: $0.label), kindPosition: $0.kindPosition)) })
				return frontier.reads.map { read in ids.id(of: read.label.map { Read(read.channel, label: ids.id(ofLabel: $0)) } ?? Read(read.channel)) }
			}
			var ownForms = [OnlyIfAvailableForm]()
			var reads = TypeFactsGraph.ownReads(of: node, forMockGeneration: forMockGeneration, ids: &ids, recordFacts: recordFacts(of:), formsReadOnlyIfAvailable: &ownForms)
			if let label = inlinePlaceBuilderReads?.labelByReader[Int32(index)] {
				reads.append(Read(.inlinePlaceBuilder, label: ids.id(ofLabel: label)))
			}
			ownFormsByNode.append(ownForms.map { formInterner.id(of: $0) })
			guard served?.row(ofNode: index) == nil else {
				if foldsServedNodesAgain {
					ownReadsOfServedNodes[index] = reads
				}
				return [Int32]()
			}
			return reads.map { ids.id(of: $0) }
		}
		// The reads of each served row a node the world folds has an edge to, which that node takes as its target's row.
		var readsTaken = [Int32]()
		if let served {
			for index in nodes.indices where served.row(ofNode: index) == nil {
				for edgeIndex in graph.edgeIndices(from: index) {
					readsTaken.append(contentsOf: served.row(ofNode: Int(graph.edgeTargets[edgeIndex])) ?? [])
				}
			}
		}
		// The folds' columns are the module's reads this world touches, numbered once for the world, so no fold is as wide as
		// the module's reads: those it gave an ID, and those of the served rows its folded nodes take.
		let readSpace = BitColumnSpace(ids: ids.readsGiven + readsTaken)
		let own = BitRows(rowCount: nodes.count, space: readSpace) { index, insert in
			ownReadsByNode[index].forEach(insert)
		}
		// By the module's label ID: as many entries as the world reads labels. A node hides what the rows it takes read as
		// well as what its world's nodes read.
		var readsByLabel = [Int32: [Int32]]()
		let readValues = ids.readValues
		var readsListed = Set<Int32>()
		func list(_ id: Int32) {
			if readValues[Int(id)].channel.asksAboutLabel, readsListed.insert(id).inserted {
				readsByLabel[readValues[Int(id)].label, default: []].append(id)
			}
		}
		ids.readsGiven.forEach(list)
		readsTaken.forEach(list)
		// Each public mock that binds its places' builders declares their labels.
		var inlinePlaceBuilderAnswersByBinder = [Int32: [Int32: Bool]]()
		for (binder, answers) in (inlinePlaceBuilderReads?.answersByBinder ?? [:]).sorted(by: { $0.key < $1.key }) {
			var answersByLabel = [Int32: Bool]()
			for (label, readsBuilder) in answers.sorted(by: { $0.key < $1.key }) {
				answersByLabel[ids.id(ofLabel: label)] = readsBuilder
			}
			inlinePlaceBuilderAnswersByBinder[binder] = answersByLabel
		}
		// A fill builds its place's property: its tree beneath it reads that label as still being built, and its own read is
		// the caller's (`Scope`'s fill, which builds the property past the caller's declarations).
		func hiddenRows(readsByLabel: [Int32: [Int32]], space: BitColumnSpace) -> (hidden: BitRows, hiddenAtEdge: BitRows) {
			let hidden = BitRows(rowCount: nodes.count, space: space) { index, insert in
				for binding in bindings[Int(bindingOffsets[index])..<Int(bindingOffsets[index + 1])] where frontiers[index] == nil {
					readsByLabel[binding.label]?.forEach(insert)
				}
				if nodes[index].key.isFill, let propertyID = nodes[index].propertyID, let label = ids.existingLabelID(of: propertyID) {
					readsByLabel[label]?.forEach(insert)
				}
				// A public mock that binds its places' builders hides their reads from beneath it only: a node's own reads are
				// never masked by its own hidden row (`ReadsFromAbove`), so a binder that reads the label itself takes its
				// parent's answer, as its binding is at its own edges alone (`AnswerTable.inlinePlaceBuilderBinding(at:of:)`).
				for label in inlinePlaceBuilderAnswersByBinder[Int32(index)]?.keys ?? [:].keys {
					readsByLabel[label]?.forEach(insert)
				}
			}
			// A call's edge to a fill hides what the fill binds as fields, which the call's other fills do not.
			var fillIndexByEdge = [Int32: Int]()
			for (index, fill) in fills.enumerated() {
				fillIndexByEdge[fill.edge] = index
			}
			let hiddenAtEdge = BitRows(rowCount: graph.edgeCount, space: space) { edge, insert in
				guard let fill = fillIndexByEdge[Int32(edge)].map({ fills[$0] }) else { return }
				for field in fillFields[Int(fill.fieldStart)..<Int(fill.fieldStart + fill.fieldCount)] {
					readsByLabel[field.label]?.forEach(insert)
				}
			}
			return (hidden, hiddenAtEdge)
		}
		let (hidden, hiddenAtEdge) = hiddenRows(readsByLabel: readsByLabel, space: readSpace)
		// Under a test, the columns of a fold of every node: the served nodes' own reads by the IDs the tables hold, and the
		// hidings of every read those give.
		var unserved: ReadColumns.Unserved?
		if foldsServedNodesAgain {
			var ownIDsOfServedNodes = [Int: [Int32]]()
			for index in ownReadsOfServedNodes.keys.sorted() {
				ownIDsOfServedNodes[index] = ownReadsOfServedNodes[index]?.map { ids.unlistedID(of: $0) }
				ownIDsOfServedNodes[index]?.forEach(list)
			}
			let unservedSpace = BitColumnSpace(ids: readSpace.ids + ownIDsOfServedNodes.values.joined())
			let unservedHiddenRows = hiddenRows(readsByLabel: readsByLabel, space: unservedSpace)
			unserved = ReadColumns.Unserved(
				own: BitRows(rowCount: nodes.count, space: unservedSpace) { index, insert in
					(ownIDsOfServedNodes[index] ?? ownReadsByNode[index]).forEach(insert)
				},
				hidden: unservedHiddenRows.hidden,
				hiddenAtEdge: unservedHiddenRows.hiddenAtEdge,
			)
		}
		// A member binds each label it rebinds at the top of its body, which its parent's edge answers for every read of the
		// label from beneath it (`answers`), so no node hides a rebound read: the reads closure keeps them, and the member's
		// made-again calls, every member any of its parents' loops make again in it, are edges of the closure. Another
		// member's rename binds that member under the rename's label and calls its function, so the parent's edge answers
		// the member's own label too; a member's rename of itself calls its own function, whose read of its own label is
		// answered as at its parent's edge.
		let madeAgain = hasLoop ? MadeAgainEdges(
			graph: graph,
			setsByEdge: madeAgainByEdge.map { $0.map { ($0.node, $0.label, $0.parentEdge, $0.reboundDeclaration, $0.memberLabel) } },
			readSpace: readSpace,
			answeredAtParentEdge: { member, parentEdge in
				var answeredLabels = [Int32]()
				for target in madeAgainByEdge[Int(parentEdge)] {
					answeredLabels.append(target.label)
					if target.memberLabel != target.label, target.node != member {
						answeredLabels.append(target.memberLabel)
					}
				}
				if let ownLabel = nodes[Int(member)].propertyID.flatMap({ ids.existingLabelID(of: $0) }) {
					answeredLabels.append(ownLabel)
				}
				return answeredLabels.flatMap { readsByLabel[$0] ?? [] }
			},
		) : nil
		GenerationWork.record(readSpace.entryCount + own.columnCount + hidden.columnCount + hiddenAtEdge.columnCount + (madeAgain?.answered.columnCount ?? 0), by: .sizingWorldFoldColumns)
		return ReadColumns(formInterner: formInterner, ownFormsByNode: ownFormsByNode, own: own, hidden: hidden, hiddenAtEdge: hiddenAtEdge, madeAgain: madeAgain, unserved: unserved, inlinePlaceBuilderAnswersByBinder: inlinePlaceBuilderAnswersByBinder)
	}
}
