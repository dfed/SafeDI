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
		let readInterner: TypeFactsInterner<Read>
		let formInterner: TypeFactsInterner<OnlyIfAvailableForm>
		let ownFormsByNode: [[Int32]]
		let own: BitRows
		let hidden: BitRows
		let hiddenAtEdge: BitRows
		let madeAgain: MadeAgainEdges?
	}

	/// The reads each node of a world makes itself and those it hides, at a node and at a fill’s edge, the forms its own
	/// receives only if available declare, and the edges its loops of builders make again.
	static func readColumns(
		of walk: TypeFactsWalk,
		forMockGeneration: Bool,
		bindings: [TypeFactsWorldBinding],
		bindingOffsets: [Int32],
		fills: [TypeFactsFill],
		fillFields: [TypeFactsFillField],
		hasLoop: Bool,
		madeAgainByEdge: [[LoopTarget]],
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

		// The reads each node makes itself, and those it hides: each read of a label it binds.
		var readInterner = TypeFactsInterner<Read>()
		// The forms each node's own receives only if available declare, by label and kind, as columns of their own.
		var formInterner = TypeFactsInterner<OnlyIfAvailableForm>()
		var ownFormsByNode = [[Int32]]()
		let ownReadsByNode = zip(nodes, frontiers).map { node, frontier in
			if let frontier {
				ownFormsByNode.append(frontier.formsRead.map { formInterner.id(of: OnlyIfAvailableForm(label: ids.id(ofLabel: $0.label), kindPosition: $0.kindPosition)) })
				return frontier.reads.map { read in readInterner.id(of: read.label.map { Read(read.channel, label: ids.id(ofLabel: $0)) } ?? Read(read.channel)) }
			}
			var ownForms = [OnlyIfAvailableForm]()
			let reads = TypeFactsGraph.ownReads(of: node, forMockGeneration: forMockGeneration, ids: &ids, recordFacts: recordFacts(of:), formsReadOnlyIfAvailable: &ownForms).map { readInterner.id(of: $0) }
			ownFormsByNode.append(ownForms.map { formInterner.id(of: $0) })
			return reads
		}
		let own = BitRows(rowCount: nodes.count, columnCount: readInterner.values.count) { index, insert in
			ownReadsByNode[index].forEach(insert)
		}
		// By the module's label ID: as many entries as the world reads labels.
		var readsByLabel = [Int32: [Int32]]()
		for (id, read) in readInterner.values.enumerated() where read.channel.asksAboutLabel {
			readsByLabel[read.label, default: []].append(Int32(id))
		}
		// A fill builds its place's property: its tree beneath it reads that label as still being built, and its own read is
		// the caller's (`Scope`'s fill, which builds the property past the caller's declarations).
		let hidden = BitRows(rowCount: nodes.count, columnCount: readInterner.values.count) { index, insert in
			for binding in bindings[Int(bindingOffsets[index])..<Int(bindingOffsets[index + 1])] where frontiers[index] == nil {
				readsByLabel[binding.label]?.forEach(insert)
			}
			if nodes[index].key.isFill, let propertyID = nodes[index].propertyID, let label = ids.existingLabelID(of: propertyID) {
				readsByLabel[label]?.forEach(insert)
			}
		}
		// A call's edge to a fill hides what the fill binds as fields, which the call's other fills do not.
		var fillIndexByEdge = [Int32: Int]()
		for (index, fill) in fills.enumerated() {
			fillIndexByEdge[fill.edge] = index
		}
		let hiddenAtEdge = BitRows(rowCount: graph.edgeCount, columnCount: readInterner.values.count) { edge, insert in
			guard let fill = fillIndexByEdge[Int32(edge)].map({ fills[$0] }) else { return }
			for field in fillFields[Int(fill.fieldStart)..<Int(fill.fieldStart + fill.fieldCount)] {
				readsByLabel[field.label]?.forEach(insert)
			}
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
			readCount: readInterner.values.count,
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
		return ReadColumns(readInterner: readInterner, formInterner: formInterner, ownFormsByNode: ownFormsByNode, own: own, hidden: hidden, hiddenAtEdge: hiddenAtEdge, madeAgain: madeAgain)
	}
}
