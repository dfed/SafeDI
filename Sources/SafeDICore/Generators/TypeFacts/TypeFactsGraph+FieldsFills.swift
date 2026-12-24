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
	/// What `fillColumns(of:…)` finds of a world’s fills.
	struct FillColumns {
		let sendability: TypeFactsFillSendability.Columns
		let fills: [TypeFactsFill]
		let fillPathEntries: [TypeFactsFillPathEntry]
		let fillFields: [TypeFactsFillField]
		let fillSitePathLabels: [Int32]
		let fillHandedMemos: [TypeFactsHandedMemo]
		let fillCaseKeys: TypeFactsInterner<String>
		let fillCaseKeyIDs: [Int32]
		let firstFieldPositionByLabelByRunStart: [Int32: [String: Int32]]
	}

	/// The fills each call of a world passes, with their fill paths, fields, refusals and handed memos, and whether each
	/// fill and each node builds in a `@Sendable` function: `fillSendability` where a fold of the same walk found it
	/// (`SeamSignatureFolds`), which depends on the walk alone.
	static func fillColumns(
		of walk: TypeFactsWalk,
		forMockGeneration: Bool,
		builtTypes: [Int32],
		handedMemoByLabelByEdge: [Int32: [String: ScopeGenerator.FillDispatcher.HandedMemo]],
		fillKeys: inout TypeFactsInterner<String>,
		ids: inout TypeFactsWorldIDs,
		fillSendability: TypeFactsFillSendability.Columns?,
	) -> FillColumns {
		let graph = walk.graph
		let nodes = graph.nodes
		let edgeEntries = walk.edgeEntries
		let edgeIsFill = walk.edgeIsFill
		let fillHoles = walk.fillHoles
		let sendabilityCalls = walk.sendabilityCalls

		// The fills each call passes, with their fill paths and whether each builds in a `@Sendable` function, and whether
		// each node does.
		let sendability = fillSendability ?? TypeFactsFillSendability.buildsInSendableFunction(
			in: graph,
			edgeIsFill: edgeIsFill,
			opensSendableFunction: nodes.map { node in
				switch TypeFactsGraph.opens(node) {
				case .sendableInstantiatorBuilder, .sendableLazyWrapper:
					true
				case .none, .instantiatorBuilder, .otherSendableFunction:
					false
				}
			},
			calls: sendabilityCalls,
			keyCount: fillKeys.values.count,
		)
		var fills = [TypeFactsFill]()
		var fillPathEntries = [TypeFactsFillPathEntry]()
		var fillFields = [TypeFactsFillField]()
		// Where each run of a call's fill fields starts in `fillFields`, laid out at its first fill.
		var fillFieldRunStarts = [TypeFactsGraph.FillFieldRunKey: Int32]()
		// The first position of each label in each run laid out, by where the run starts, which the module made once.
		var firstFieldPositionByLabelByRunStart = [Int32: [String: Int32]]()
		var fillSitePathLabels = [Int32]()
		var fillHandedMemos = [TypeFactsHandedMemo]()
		// Each fill's case nested by type, which one fill of a call generates the code of (`TypeFactsDrawnFills`); a place with
		// no such case is a case of its own, named by its fill key, which names no case: a case's key ends in its name, a
		// fill key in the place's path.
		var fillCaseKeys = TypeFactsInterner<String>()
		var fillCaseKeyIDs = [Int32]()
		// A production world's fills, which it refuses where they close a cycle on their paths, read the world's scopes as
		// path entries; a mock world refuses every fill.
		var pathEntries = forMockGeneration || fillHoles.isEmpty ? nil : FillPathEntries(of: graph)
		for (edge, hole) in fillHoles {
			fillCaseKeyIDs.append(fillCaseKeys.id(of: hole.enumPlace == nil ? ScopeGenerator.fillKey(of: hole) : ScopeGenerator.fillCaseKey(of: hole)))
			let source = TypeFactsGraph.source(ofEdge: Int(edge), in: graph)
			let isPublicMock = nodes[source].scope.publicMockCall != nil
			let stackStart = Int32(fillPathEntries.count)
			for (property, concreteType) in zip(hole.fillPropertyStack, hole.fillConcreteTypeStack) {
				fillPathEntries.append(TypeFactsFillPathEntry(property: ids.id(of: property), concreteType: ids.id(ofType: concreteType)))
			}
			// A fill binds each field of its place but one bound from a parameter the seam defers, which it reads from the
			// caller's scope as inline does, unless the place is passed up from a seam the seam calls, whose memo it reads
			// from the struct (`ScopeGeneratorUnderConstruction.fillUnderConstruction`).
			// A deferred parameter's field it binds from the struct, it binds as the memo, whose instance its tree reads where
			// it reads the value: a place passed up from a seam the seam calls, or a field some route hands the fill a memo of,
			// which the fill takes in the memo's form (`Scope.boundFill(_:readsDeferredFieldsFromStruct:deferredLabelsBoundFromStruct:deferredLabelsBoundByValue:)`).
			let bindsDeferredFields = hole.innerSeamType != nil && !isPublicMock
			let handedMemoByLabel = handedMemoByLabelByEdge[edge] ?? [:]
			let fieldStart: Int32
			let fieldCount: Int32
			// A fill of a call whose fields the module shares as runs binds a prefix of its run, which the world lays out once
			// per call, reading the fields' IDs by class (`PublicMockCall.FilledPlaceFieldRuns`); a run holds no memo's form.
			if handedMemoByLabel.isEmpty, let run = TypeFactsGraph.fillFieldRun(of: hole, madeBy: nodes[source], calledType: builtTypes[source]) {
				let (key, placement, runs) = (run.key, run.placement, run.runs)
				fieldStart = fillFieldRunStarts[key] ?? {
					let start = Int32(fillFields.count)
					for field in runs.internedRuns[placement.run] {
						fillFields.append(TypeFactsFillField(label: ids.id(of: field.label), property: ids.id(of: field.property), declaringType: ids.id(of: field.declaringType), isMemo: false))
					}
					fillFieldRunStarts[key] = start
					firstFieldPositionByLabelByRunStart[start] = runs.firstPositionByLabelByRun[placement.run]
					return start
				}()
				fieldCount = Int32(placement.count)
			} else {
				fieldStart = Int32(fillFields.count)
				for field in hole.fields where !field.isDeferredParameter || bindsDeferredFields || handedMemoByLabel[field.property.label] != nil {
					let bound = handedMemoByLabel[field.property.label].map { field.handedAsMemo($0) } ?? field
					let property = bound.isDeferredParameter ? bound.bindingItsMemo.memoProperty : bound.property
					fillFields.append(TypeFactsFillField(label: ids.id(ofLabel: field.property.label), property: ids.id(of: property), declaringType: ids.id(ofType: field.declaringType), isMemo: bound.isDeferredParameter))
				}
				fieldCount = Int32(fillFields.count) - fieldStart
			}
			let refusal: TypeFactsFillRefusal? = if forMockGeneration {
				.mockWorld
			} else if pathEntries?.closesCycleOnItsPath(fillAt: Int(edge), hole: hole, in: graph) == true {
				.closer
			} else if hole.ways.contains(where: { !$0.cycleReentryDeclarations.isEmpty || !$0.reenteringCallDeclarations.isEmpty || !$0.reenteringPlaceFields.isEmpty }) || TypeFactsGraph.callsItsSeamAgain(fillAt: Int(edge), calledType: builtTypes[source], builtTypes: builtTypes, in: graph) {
				.cycleReentry
			} else {
				nil
			}
			let sitePathStart = Int32(fillSitePathLabels.count)
			for property in hole.pathBeforePropertyInItsFill {
				fillSitePathLabels.append(ids.id(ofLabel: property.label))
			}
			// By label, so no dictionary's order reaches the column.
			let handedMemoStart = Int32(fillHandedMemos.count)
			for (label, memo) in handedMemoByLabel.sorted(by: { $0.key < $1.key }) {
				fillHandedMemos.append(TypeFactsHandedMemo(label: ids.id(ofLabel: label), property: ids.id(of: memo.property), deferral: memo.deferral))
			}
			fills.append(TypeFactsFill(
				edge: edge,
				calledType: builtTypes[source],
				isPublicMock: isPublicMock,
				holeIndex: edgeEntries[Int(edge)],
				filledHoleOwnerType: ids.id(ofType: hole.ownerType),
				stackStart: stackStart,
				stackCount: Int32(fillPathEntries.count) - stackStart,
				fieldStart: fieldStart,
				fieldCount: fieldCount,
				refusal: refusal,
				sitePathStart: sitePathStart,
				sitePathCount: Int32(fillSitePathLabels.count) - sitePathStart,
				holeIsSendable: hole.isSendable,
				buildsInSendableFunction: sendability.fillBuildsInSendableFunction[Int(edge)],
				key: fillKeys.id(of: ScopeGenerator.fillKey(of: hole)),
				handedMemoStart: handedMemoStart,
				handedMemoCount: Int32(fillHandedMemos.count) - handedMemoStart,
			))
		}
		return FillColumns(sendability: sendability, fills: fills, fillPathEntries: fillPathEntries, fillFields: fillFields, fillSitePathLabels: fillSitePathLabels, fillHandedMemos: fillHandedMemos, fillCaseKeys: fillCaseKeys, fillCaseKeyIDs: fillCaseKeyIDs, firstFieldPositionByLabelByRunStart: firstFieldPositionByLabelByRunStart)
	}
}

/// The scopes of a world as entries of a fill's path, a property's label with the type built as it, each numbered once by
/// value, so that each fill's walk of its tree compares numbers (`closesCycleOnItsPath(fillAt:hole:in:)`), and a fill none of
/// whose path's entries any scope of the world is built as walks nothing.
private struct FillPathEntries {
	init(of graph: OrderedGraph<TypeFactsDeclaration>) {
		var idByEntry = [Entry: Int32]()
		entryOfNode = graph.nodes.map { declaration in
			guard declaration.key.leaf == .none, let property = declaration.property else { return -1 }
			let entry = Entry(label: property.label, concreteType: declaration.scope.instantiable.concreteInstantiable)
			if let id = idByEntry[entry] {
				return id
			} else {
				let id = Int32(idByEntry.count)
				idByEntry[entry] = id
				return id
			}
		}
		self.idByEntry = idByEntry
		visitedByFill = [Int](repeating: -1, count: graph.nodes.count)
	}

	/// Whether a scope of the tree of the fill at `edge` builds a property of the path the fill is built beneath for that
	/// path's type (`Hole.fillPropertyStack`, `Hole.fillConcreteTypeStack`), by label and type, wider than cycle validation:
	/// such a scope closes a cycle on the path of the seam the fill fills.
	mutating func closesCycleOnItsPath(fillAt edge: Int, hole: SeamSignature.Hole, in graph: OrderedGraph<TypeFactsDeclaration>) -> Bool {
		var pathEntries = [Int32]()
		for (property, concreteType) in zip(hole.fillPropertyStack, hole.fillConcreteTypeStack) {
			if let id = idByEntry[Entry(label: property.label, concreteType: concreteType)] {
				pathEntries.append(id)
			}
		}
		guard !pathEntries.isEmpty else { return false }
		let fill = Int(graph.edgeTargets[edge])
		visitedByFill[fill] = edge
		var pending = [fill]
		while let node = pending.popLast() {
			if pathEntries.contains(entryOfNode[node]) {
				return true
			}
			for target in graph.edges(from: node) where visitedByFill[Int(target)] != edge {
				visitedByFill[Int(target)] = edge
				pending.append(Int(target))
			}
		}
		return false
	}

	/// A property of a path and the type built as it, as spelled.
	private struct Entry: Hashable {
		let label: String
		let concreteType: TypeDescription
	}

	/// Each node's entry, or -1 for a node no scope builds as a property: a root, an alias or a hole.
	private let entryOfNode: [Int32]
	private let idByEntry: [Entry: Int32]
	/// The edge of the last fill whose walk reached each node, so that one column serves every fill's walk.
	private var visitedByFill: [Int]
}

extension TypeFactsGraph {
	/// Whether the fill of `edge` builds its tree in a `@Sendable` function: one its edge opens, or one made `@Sendable`
	/// where a `@Sendable` function that does not enclose it refers to it (`TypeFactsFillSendability`), whose places a mock
	/// then takes `@Sendable` builders of. The fills are in edge order, so the fill is found by halving.
	func fillBuildsInSendableFunction(atEdge edge: Int) -> Bool {
		guard !edgeFacts[edge].opens.isSendable else { return true }
		var lower = 0
		var upper = fills.count
		while lower < upper {
			let middle = (lower + upper) / 2
			if Int(fills[middle].edge) < edge {
				lower = middle + 1
			} else {
				upper = middle
			}
		}
		return lower < fills.count && Int(fills[lower].edge) == edge && fills[lower].buildsInSendableFunction
	}
}
