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
	/// Whether each node builds, itself or beneath it, a call with a fill that is `Sendable`, is made in a `@Sendable`
	/// function, or builds a cycle or a `Sendable` builder. A call’s fill reads what the call is forwarded from the call, never
	/// from the caller, so the caller needn’t build its own declaration of it first. But 2.4.6 orders a caller’s children that
	/// way only where the caller builds such a call, and elsewhere builds its declaration before the call. A test names the
	/// overrides of `SafeDIOverrides` in that order, so it stays. Linear in the graph’s edges.
	private static func buildersOfCallsWhoseFillsReadForwardedValues(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		fillHoles: [(edge: Int32, hole: SeamSignature.Hole)],
		sendableFunctions: SendableFunctionColumns,
	) -> [Bool] {
		let nodeCount = graph.nodes.count
		var readCount = graph.edgeCount + fillHoles.count
		defer { GenerationWork.record(readCount, by: .findingFillsThatReadForwardedValues) }
		var isMadeInSendableFunction = [Bool](repeating: false, count: nodeCount)
		for edge in 0..<graph.edgeCount where sendableFunctions.opensByEdge[edge].isSendable {
			isMadeInSendableFunction[Int(graph.edgeTargets[edge])] = true
		}
		var nodesByComponent = [[Int]](repeating: [], count: graph.componentCount)
		for node in 0..<nodeCount {
			nodesByComponent[graph.component(of: node)].append(node)
		}
		// Whether `isMarked` marks a node or some node beneath it. A component comes after every component it reaches.
		func reachesNode(_ isMarked: (Int) -> Bool) -> [Bool] {
			var reachesByComponent = [Bool](repeating: false, count: nodesByComponent.count)
			for (component, nodes) in nodesByComponent.enumerated() {
				reachesByComponent[component] = nodes.contains { node in
					readCount += 1
					return isMarked(node) || graph.edgeIndices(from: node).contains { edge in
						readCount += 1
						return reachesByComponent[graph.component(of: Int(graph.edgeTargets[edge]))]
					}
				}
			}
			return (0..<nodeCount).map { reachesByComponent[graph.component(of: $0)] }
		}
		let buildsCycleOrSendableBuilder = reachesNode { node in
			graph.isOnCycle(node) || graph.edgeIndices(from: node).contains { edge in
				readCount += 1
				return graph.isReentered(edge) || sendableFunctions.opensByEdge[edge].isSendable
			}
		}
		var isSuchCall = [Bool](repeating: false, count: nodeCount)
		for (edge, hole) in fillHoles {
			let call = TypeFactsGraph.source(ofEdge: Int(edge), in: graph)
			if hole.property.propertyType.isSendable || isMadeInSendableFunction[call] || buildsCycleOrSendableBuilder[Int(graph.edgeTargets[Int(edge)])] {
				isSuchCall[call] = true
			}
		}
		return reachesNode { isSuchCall[$0] }
	}

	/// What orders the children of each scope of a world (`SiblingOrder.order(of:receives:facts:)`).
	struct SiblingOrderReceives {
		/// What each node’s subtree receives, with what its calls’ fills read of the scope that makes the call.
		fileprivate let receives: TypeFactsReceives
		/// The same without what a call’s fill reads of the values the call is forwarded.
		fileprivate let receivesWithoutForwarded: TypeFactsReceives
		/// Whether each node orders its children by `receivesWithoutForwarded`
		/// (`buildersOfCallsWhoseFillsReadForwardedValues(of:fillHoles:sendableFunctions:)`); empty where no node does.
		fileprivate let leavesOutForwarded: [Bool]

		/// What orders the children of the scope at `node`.
		func ofChildren(of node: Int) -> TypeFactsReceives {
			!leavesOutForwarded.isEmpty && leavesOutForwarded[node] ? receivesWithoutForwarded : receives
		}
	}

	/// What `receiveColumns(of:…)` finds of a world’s receives, which `Fields.init(walk:…)` reads.
	struct ReceiveColumns {
		let ownOnlyIfAvailable: [[Int32]]
		let ownEscapingTypeColumn: [Int32]
		let ownEscapingTypeOffsets: [Int32]
		let childProperties: [(instance: Int32, aliasFulfilling: Int32)]
		let comparesForms: Bool
		let propertyFactsOfNodes: TypeFactsPropertyFacts
		let handedMemoByLabelByEdge: [Int32: [String: ScopeGenerator.FillDispatcher.HandedMemo]]
		let aliasHiddenColumnCount: Int
		let placesLeftNil: [PlaceOfCallLeftNil]
		let receives: TypeFactsReceives
		let siblingOrderReceives: SiblingOrderReceives
		let rootLevelReceives: TypeFactsReceives?
		let rootLevelSiblingOrderReceives: TypeFactsReceives?
		/// The mock root's pins of the labels its mock binds in several forms (`TypeFactsMockRootPins.pinning(labels:)`).
		let mockRootPins: TypeFactsMockRootPins?
	}

	/// Every child's property, and the fulfilling property of each alias, compared by the folds.
	static func childProperties(of nodes: [TypeFactsDeclaration], ids: inout TypeFactsWorldIDs) -> [(instance: Int32, aliasFulfilling: Int32)] {
		let interner = ids.interner
		return nodes.map { node in
			// A leaf's property has no ID of the run's, so the world reads its instance by value.
			let instance: Int32 = if let propertyID = node.propertyID {
				interner.instanceProperty(of: propertyID).map { ids.id(of: $0) } ?? -1
			} else if let property = node.property {
				(node.key.leaf == .alias ? property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding : property.asLazilyInstantiatedInstanceProperty).map { ids.id(of: $0) } ?? -1
			} else {
				-1
			}
			let aliasFulfilling = node.isOnlyIfAvailableAlias ? node.aliasFulfillingProperty.map { ids.id(of: $0) } ?? -1 : -1
			return (instance, aliasFulfilling)
		}
	}

	/// The receives of each node of a world and what they fold to: each node’s own receives and declarations, the rows of
	/// what each subtree receives from above it, with fills and aliases, and what orders each scope’s children.
	static func receiveColumns(
		of walk: TypeFactsWalk,
		forMockGeneration: Bool,
		hasRoot _: Bool,
		mockRootPins: TypeFactsMockRootPins?,
		makesFillsAtEveryCall: Bool,
		nodeProperties: [Int32],
		builtTypes: [Int32],
		sendableFunctions: SendableFunctionColumns,
		ids: inout TypeFactsWorldIDs,
		recordFacts recordFactsByRecord: inout TypeFactsRecordFacts.ByRecord,
	) -> ReceiveColumns {
		let graph = walk.graph
		let nodes = graph.nodes
		let edgeIsFill = walk.edgeIsFill
		let fillHoles = walk.fillHoles
		let fillsOfCalls = walk.fillsOfCalls
		// What each record of the world gives its facts, made once per record (`TypeFactsRecordFacts`).
		func recordFacts(of scope: ConstructionScope) -> TypeFactsRecordFacts {
			recordFactsByRecord.facts(of: scope)
		}

		// The receives of each node, its declarations, and the properties they compare.
		var ownRequired = [[Int32]]()
		var ownOnlyIfAvailable = [[Int32]]()
		var ownOnlyIfAvailableUnwrapped = [[Int32]]()
		// Those of them written with one optional or none, and whether any was written with more (`Instantiable.writtenTypesReadAsOptional`).
		var ownOnlyIfAvailableUnwrappedAsWritten = [[Int32]]()
		var readsSeveralOptionals = false
		// Each node's own receives only if available with the dependency that makes each, which the mock root's pins judge.
		var ownOnlyIfAvailableReceives = [[OwnOnlyIfAvailableReceive]](repeating: [], count: nodes.count)
		var declared = [[Int32]]()
		var ownEscapingTypeColumn = [Int32]()
		var ownEscapingTypeOffsets = [Int32]()
		// What each call of another module's public mock receives only if available, and what it passes of those, which
		// `PublicMockCallReceiveRows` folds; empty in a world that calls no public mock.
		var ownReceivedOnlyIfAvailableByCall = [[Int32]](repeating: [], count: nodes.count)
		var ownPassedOnlyIfAvailableByCall = [[Int32]](repeating: [], count: nodes.count)
		var holdsPublicMockCall = false
		ownRequired.reserveCapacity(nodes.count)
		for (index, node) in nodes.enumerated() {
			var required = [Int32]()
			var onlyIfAvailable = [Int32]()
			var onlyIfAvailableUnwrapped = [Int32]()
			var onlyIfAvailableUnwrappedAsWritten = [Int32]()
			func readOnlyIfAvailable(_ property: Property, by dependency: Property?) {
				let unwrapped = ids.id(of: property.asUnwrappedProperty)
				onlyIfAvailableUnwrapped.append(unwrapped)
				if let dependency, node.scope.instantiable.writtenTypesReadAsOptional?[dependency.label] != nil {
					readsSeveralOptionals = true
				} else {
					onlyIfAvailableUnwrappedAsWritten.append(unwrapped)
				}
			}
			var declaredByNode = [Int32]()
			var escaping = [Int32]()
			switch node.key.leaf {
			case .alias:
				if let fulfillingProperty = node.aliasFulfillingProperty {
					if node.isOnlyIfAvailableAlias {
						onlyIfAvailable.append(ids.id(of: fulfillingProperty))
						if let dependency = node.scope.instantiable.dependencies.first(where: { $0.property == node.property }) {
							ownOnlyIfAvailableReceives[index].append(OwnOnlyIfAvailableReceive(property: ids.id(of: fulfillingProperty), dependency: dependency))
						}
						readOnlyIfAvailable(fulfillingProperty, by: node.property)
					} else {
						required.append(ids.id(of: fulfillingProperty))
					}
				}
			case .hole:
				break
			case .none:
				let recordIDs = recordFacts(of: node.scope)
				// A world's root is handed its forwarded properties by no scope above it, so they hide nothing its tree receives
				// but the instances of the wrappers among them, which its tree reads from those wrappers.
				let isRoot = node.property == nil
				for property in isRoot ? recordIDs.declaredAtRoot : recordIDs.declaredBeneathRoot {
					declaredByNode.append(ids.id(of: property))
				}
				let aliasIsDeclared = isRoot ? recordIDs.aliasIsDeclaredAtRoot : recordIDs.aliasIsDeclaredBeneathRoot
				let publicMockCall = node.scope.publicMockCall
				if let publicMockCall {
					holdsPublicMockCall = true
					for parameter in publicMockCall.passedParameters where parameter.dependency.source == .received(onlyIfAvailable: true) {
						ownPassedOnlyIfAvailableByCall[index].append(ids.id(of: parameter.dependency.property))
					}
				}
				for (dependencyIndex, dependency) in node.scope.instantiable.dependencies.enumerated() {
					switch dependency.source {
					case .instantiated, .forwarded:
						continue
					case let .received(isOnlyIfAvailable):
						let property = dependency.property
						if isOnlyIfAvailable {
							onlyIfAvailable.append(ids.id(of: property))
							readOnlyIfAvailable(property, by: property)
							ownOnlyIfAvailableReceives[index].append(OwnOnlyIfAvailableReceive(property: ids.id(of: property), dependency: dependency))
							if publicMockCall != nil {
								ownReceivedOnlyIfAvailableByCall[index].append(ids.id(of: property))
							}
						} else {
							required.append(ids.id(of: property))
						}
					case let .aliased(fulfillingProperty, _, isOnlyIfAvailable):
						guard !aliasIsDeclared[dependencyIndex] else { continue }
						if isOnlyIfAvailable {
							onlyIfAvailable.append(ids.id(of: fulfillingProperty))
							readOnlyIfAvailable(fulfillingProperty, by: dependency.property)
							ownOnlyIfAvailableReceives[index].append(OwnOnlyIfAvailableReceive(property: ids.id(of: fulfillingProperty), dependency: dependency))
						} else {
							required.append(ids.id(of: fulfillingProperty))
						}
					}
				}
				for type in recordIDs.ownTypesDeclaredEscaping {
					escaping.append(ids.id(ofType: type))
				}
			}
			ownRequired.append(required)
			ownOnlyIfAvailable.append(onlyIfAvailable)
			ownOnlyIfAvailableUnwrapped.append(onlyIfAvailableUnwrapped)
			ownOnlyIfAvailableUnwrappedAsWritten.append(onlyIfAvailableUnwrappedAsWritten)
			declared.append(declaredByNode)
			ownEscapingTypeOffsets.append(Int32(ownEscapingTypeColumn.count))
			ownEscapingTypeColumn += escaping
		}
		ownEscapingTypeOffsets.append(Int32(ownEscapingTypeColumn.count))
		// A seam call whose tree requires a pass-through through an alias received only if available requires it too.
		var ownRequiredThroughAlias = nodes.enumerated().map { _, node -> [Int32] in
			guard node.key.leaf == .none, let seamCall = node.scope.seamCall else { return [] }
			return seamCall.requiredThroughAliasProperties.sorted().map { ids.id(of: $0) }
		}
		let childProperties = Self.childProperties(of: nodes, ids: &ids)
		// The forms a property provides and those a receive only if available of it reads are compared only where a receive
		// only if available, an alias, a fill or a call another tree answers can read them; a production world with none of
		// these, an ordinary module's, interns no form of its properties.
		let comparesForms = forMockGeneration
			|| ownOnlyIfAvailable.contains { !$0.isEmpty }
			|| nodes.contains { node in
				node.key.leaf == .alias || node.key.isFill || !node.scope.holeArguments.isEmpty || node.scope.seamCall != nil || node.scope.publicMockCall != nil
			}
		let propertyFactsOfNodes = ids.propertyFacts(comparesForms: comparesForms)

		// The masks of what each node provides: a property it declares or forwards, the optional form of one, and, for a
		// receive only if available, each form it reads.
		var propertiesByUnwrapped = [Int32: [Int32]]()
		var propertiesByFormRead = [Int32: [Int32]]()
		for property in ids.propertiesGiven {
			propertiesByUnwrapped[propertyFactsOfNodes.unwrapped[Int(property)], default: []].append(property)
			for form in propertyFactsOfNodes.formsRead(by: property) {
				propertiesByFormRead[form, default: []].append(property)
			}
		}
		// The rows over properties hold the world's own, never every property of the module's tables, which number them.
		let propertySpace = BitColumnSpace(ids: ids.propertiesGiven)
		func provided(by node: Int, _ insert: (Int32) -> Void) {
			for property in declared[node] {
				insert(property)
				propertiesByUnwrapped[property]?.forEach(insert)
			}
		}
		func providesAFormRead(by node: Int, _ insert: (Int32) -> Void) {
			for property in declared[node] {
				propertiesByFormRead[property]?.forEach(insert)
			}
		}
		func followsEdge(_ edge: Int) -> Bool {
			!edgeIsFill[edge]
		}
		let requiredRows = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in ownRequired[node].forEach(insert) },
			hidden: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in provided(by: node, insert) },
			followsEdge: followsEdge,
		).rows
		let onlyIfAvailableHidden = BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in
			provided(by: node, insert)
			providesAFormRead(by: node, insert)
		}
		let onlyIfAvailableRows = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in ownOnlyIfAvailable[node].forEach(insert) },
			hidden: onlyIfAvailableHidden,
			followsEdge: followsEdge,
		).rows
		let onlyIfAvailableUnwrappedIncludingRequired = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in ownOnlyIfAvailableUnwrapped[node].forEach(insert) },
			hidden: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in providesAFormRead(by: node, insert) },
			followsEdge: followsEdge,
		).rows
		let received = BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in
			requiredRows.columns(inRow: node).forEach(insert)
			onlyIfAvailableRows.columns(inRow: node).forEach(insert)
		}
		// What a seam's caller is asked for counts the receives inside the fills its tree's seam calls pass
		// (`ScopeGenerator.requiredReceivedProperties`), so a second fold follows every edge. A world without fills
		// shares the first.
		// Along a fill edge, what the fill binds from the site's scope struct hides the fill's reads of it from the caller:
		// the place's fields, but where some route hands the fill a memo, the memo's (`FillsOfCall.structBindings`).
		let requiredIncludingFillsRows: BitRows
		let fillRows: (bound: BitRows, hiddenFromCaller: BitRows, onlyIfAvailableIncludingFills: BitRows)?
		// The memo each fill takes of each label some route hands it one of (`TypeFactsFill.handedMemoStart`).
		var handedMemoByLabelByEdge = [Int32: [String: ScopeGenerator.FillDispatcher.HandedMemo]]()
		// The labels each seam call's fill binds from the site's struct but reads of the caller's scope on some route, which
		// hide nothing from the caller (`ScopeGenerator.FillStructBindingLabels.hiddenLabels`), by the fill's edge.
		var fillCallerReadLabelsByEdge = [Int32: Set<String>]()
		var placesLeftNil = [PlaceOfCallLeftNil]()
		if fillHoles.isEmpty {
			requiredIncludingFillsRows = requiredRows
			fillRows = nil
		} else {
			var fillStructBindingLabelsByEdge = [Int32: ScopeGenerator.FillStructBindingLabels]()
			// A public mock's call's bindings are its record's, by the generator's IDs, which the world looks up by class: the
			// record's properties are every world's that reaches the call, so a lookup by value would hash each again in each.
			var fillStructBindingIDsByEdge = [Int32: ScopeRecord.FillStructBindingIDs]()
			let propertyValues = ids.propertyValues
			for fillsOfCall in fillsOfCalls {
				if fillsOfCall.isPublicMockCall {
					fillStructBindingIDsByEdge.merge(fillsOfCall.publicMockCallBindingIDsByEdge()) { bindingIDs, _ in bindingIDs }
				} else {
					let (labelsByEdge, memoByLabelByEdge) = fillsOfCall.structBindingLabels(receivedByFillTarget: { edge in
						Set(received.columns(inRow: Int(graph.edgeTargets[Int(edge)])).map { propertyValues[Int($0)] })
					})
					fillStructBindingLabelsByEdge.merge(labelsByEdge) { labels, _ in labels }
					for (edge, labels) in labelsByEdge {
						if let hiddenLabels = labels.hiddenLabels {
							fillCallerReadLabelsByEdge[edge] = labels.boundLabels.subtracting(hiddenLabels)
						}
					}
					handedMemoByLabelByEdge.merge(memoByLabelByEdge) { memoByLabel, _ in memoByLabel }
				}
			}
			// Each fill edge's world IDs of what its fill binds, and of that what hides the fill's reads from the caller.
			var (boundIDsByEdge, hiddenFromCallerIDsByEdge) = fillStructBindingWorldIDs(byLabel: fillStructBindingLabelsByEdge, byGeneratorID: fillStructBindingIDsByEdge, ids: &ids)
			func rows(_ idsByEdge: [Int32: [Int32]]) -> BitRows {
				BitRows(rowCount: graph.edgeCount, space: propertySpace) { edge, insert in
					for id in idsByEdge[Int32(edge)] ?? [] {
						insert(id)
						propertiesByUnwrapped[id]?.forEach(insert)
					}
				}
			}
			func foldedIncludingFills(hiddenAtEdge hiddenFromCaller: BitRows) -> (required: BitRows, onlyIfAvailable: BitRows) {
				let required = ReadsFromAbove(
					graph: graph,
					own: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in ownRequired[node].forEach(insert) },
					hidden: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in provided(by: node, insert) },
					hiddenAtEdge: hiddenFromCaller,
				).rows
				let onlyIfAvailable = ReadsFromAbove(
					graph: graph,
					own: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in ownOnlyIfAvailable[node].forEach(insert) },
					hidden: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in
						provided(by: node, insert)
						providesAFormRead(by: node, insert)
					},
					hiddenAtEdge: hiddenFromCaller,
				).rows
				return (required, onlyIfAvailable)
			}
			var hiddenFromCaller = rows(hiddenFromCallerIDsByEdge)
			var rowsIncludingFills = foldedIncludingFills(hiddenAtEdge: hiddenFromCaller)
			// A fill that reads a label it isn’t handed is an error, and a place that SafeDI 2.4.6 never asked for stays `nil`
			// where its fill is one or leads to one (`PlacesLeftNil`), so all its fill reads is hidden from the caller. Found
			// here and not from the findings (`DependencyTreeGenerator.placesLeftNil(for:in:of:)`), because every module that
			// calls a library type works out that type's signature, and only the type's own module judges its fills. Every fill is
			// judged by the reads as they are with every fill made, as the findings are; what a fill left out would read is
			// hidden from the fills around it by the second fold.
			let boundRows = rows(boundIDsByEdge)
			// The labels each fill's tree reads, once however many places the type fills.
			var labelsReadByTarget = [Int32: (required: Set<String>, onlyIfAvailable: Set<String>)]()
			var comparedLabelCount = 0
			func labelsRead(byTarget target: Int32) -> (required: Set<String>, onlyIfAvailable: Set<String>) {
				if let known = labelsReadByTarget[target] {
					return known
				} else {
					let required = rowsIncludingFills.required.columns(inRow: Int(target)).map { propertyValues[Int($0)].label }
					let onlyIfAvailable = rowsIncludingFills.onlyIfAvailable.columns(inRow: Int(target)).map { propertyValues[Int($0)].label }
					comparedLabelCount += required.count + onlyIfAvailable.count
					let labels = (required: Set(required), onlyIfAvailable: Set(onlyIfAvailable))
					labelsReadByTarget[target] = labels
					return labels
				}
			}
			// What each fill's tree reads of each label, once however many places the type fills.
			var readsByLabelByTarget = [Int32: [String: [(id: Int32, property: Property, isRequired: Bool)]]]()
			func readsByLabel(byTarget target: Int32) -> [String: [(id: Int32, property: Property, isRequired: Bool)]] {
				if let known = readsByLabelByTarget[target] {
					return known
				} else {
					let required = rowsIncludingFills.required.columns(inRow: Int(target)).map { ($0, true) }
					let onlyIfAvailable = rowsIncludingFills.onlyIfAvailable.columns(inRow: Int(target)).map { ($0, false) }
					comparedLabelCount += required.count + onlyIfAvailable.count
					let reads = Dictionary(grouping: (required + onlyIfAvailable).map { id, isRequired in (id: id, property: propertyValues[Int(id)], isRequired: isRequired) }, by: \.property.label)
					readsByLabelByTarget[target] = reads
					return reads
				}
			}
			/// The labels of `notHanded` for which the tree of an edge's fill is refused: those it requires, and those other than
			/// `ownLabel` that it reads only if available in a form that the ways which don't hand them bind. The smaller set is looked
			/// up in the other, so that a place that lacks many labels costs no more than what its fill reads.
			func labelsRefusing(_ notHanded: SeamSignature.Hole.LabelsNotHanded, atEdge edge: Int32, butOnlyIfAvailable ownLabel: String) -> Set<String> {
				let labels = notHanded.labels
				func read(_ readLabels: Set<String>) -> Set<String> {
					comparedLabelCount += min(readLabels.count, labels.count)
					return readLabels.count < labels.count ? readLabels.intersection(labels) : labels.intersection(readLabels)
				}
				let target = graph.edgeTargets[Int(edge)]
				let readLabels = labelsRead(byTarget: target)
				let labelsRequired = read(readLabels.required)
				return labelsRequired.union(read(readLabels.onlyIfAvailable).filter { label in
					guard label != ownLabel, !labelsRequired.contains(label) else { return false }
					let reads = readsByLabel(byTarget: target)[label] ?? []
					comparedLabelCount += reads.count
					return reads.contains { !$0.isRequired && notHanded.refuses(onlyIfAvailableReadOf: $0.property) }
				})
			}
			/// Whether the tree of an edge's fill reads a label in a form that the field of `hole` doesn't give it. A place that
			/// carries no label costs nothing.
			func readsAnotherForm(atEdge edge: Int32, than hole: SeamSignature.Hole) -> Bool {
				hole.refusesFill { label in
					comparedLabelCount += 1
					return (readsByLabel(byTarget: graph.edgeTargets[Int(edge)])[label] ?? []).compactMap { id, property, isRequired in
						// A fill that reads the place it builds only if available is handed `nil` for it, as inline.
						guard isRequired || ScopeGenerator.isBuilder(hole.property) || !hole.builds(property) else { return nil }
						return (property, isRequired, handedMemoByLabelByEdge[edge]?[label] != nil && boundRows.contains(id, inRow: Int(edge)))
					}
				}
			}
			// The forms are looked at only where some place can stay `nil`, since none of a fill's reads is hidden elsewhere.
			let somePlaceCanStayNil = fillsOfCalls.contains(where: \.fillsPlaceBuiltOnlyIfAvailable)
			let edgesOfRefusedFills = fillsOfCalls.flatMap { $0.edgesOfRefusedFills(fillReads: { !labelsRefusing($0, atEdge: $1, butOnlyIfAvailable: $2).isEmpty }) { edge, hole in somePlaceCanStayNil && readsAnotherForm(atEdge: edge, than: hole) } }
			let edgesThatCanStayNil = edgesOfRefusedFills.isEmpty ? [] : Set(fillsOfCalls.flatMap { $0.edgesOfPlacesThatCanStayNil() }.map(Int.init))
			if !edgesThatCanStayNil.isEmpty {
				var edgesByTarget = [Int: [Int]]()
				for (edge, target) in graph.edgeTargets.enumerated() {
					edgesByTarget[Int(target), default: []].append(edge)
				}
				GenerationWork.record(graph.edgeCount, by: .findingPlacesLeftNil)
				func steps(leadingTo refused: [Int]) -> [(step: Int, refused: Int)] {
					PlacesLeftNil.steps(
						for: refused,
						stepsInto: { edgesByTarget[$0] ?? [] },
						source: graph.source(ofEdge:),
						canStayNil: edgesThatCanStayNil.contains,
					)
				}
				let stepsLeftNil = steps(leadingTo: edgesOfRefusedFills.map(Int.init))
				let makesRefusedFills = fillsOfCalls.contains { $0.scope.seamCall?.makesRefusedFills == true }
				for (step, _) in stepsLeftNil where !makesRefusedFills {
					let target = Int(graph.edgeTargets[step])
					hiddenFromCallerIDsByEdge[Int32(step), default: []] += rowsIncludingFills.required.columns(inRow: target) + rowsIncludingFills.onlyIfAvailable.columns(inRow: target)
				}
				let edgesLeftNil = Set(stepsLeftNil.map(\.step))
				// The steps that lead to a fill that is an error. What such a place stays `nil` for isn’t what its own fill reads.
				let edgesLeadingToRefusedFills = makesRefusedFills ? Set(steps(leadingTo: edgesOfRefusedFills.map(Int.init).filter { !edgesThatCanStayNil.contains($0) }).map(\.step)) : []
				func labelsNotHanded(atEdge edge: Int32, of hole: SeamSignature.Hole, lacking labels: SeamSignature.Hole.LabelsNotHanded) -> Set<String>? {
					guard makesRefusedFills, !edgesLeadingToRefusedFills.contains(Int(edge)), !readsAnotherForm(atEdge: edge, than: hole) else { return nil }
					return labelsRefusing(labels, atEdge: edge, butOnlyIfAvailable: hole.property.label)
				}
				placesLeftNil = fillsOfCalls.flatMap { call in
					call.placesLeftNil(atEdges: edgesLeftNil, builtType: { nodes[Int(graph.edgeTargets[$0])].scope.instantiable.concreteInstantiable }, labelsNotHanded: labelsNotHanded)
				}
				if !makesRefusedFills {
					hiddenFromCaller = rows(hiddenFromCallerIDsByEdge)
					rowsIncludingFills = foldedIncludingFills(hiddenAtEdge: hiddenFromCaller)
				}
			}
			GenerationWork.record(comparedLabelCount, by: .findingPlacesLeftNil)
			requiredIncludingFillsRows = rowsIncludingFills.required
			fillRows = (boundRows, hiddenFromCaller, rowsIncludingFills.onlyIfAvailable)
		}
		// What only the calls of other modules' public mocks receive, and what they pass, folded as `onlyIfAvailableRows`
		// folds every receive only if available: the receives of the calls, and those of every other receiver, apart.
		let publicMockCallRows: PublicMockCallReceiveRows?
		if holdsPublicMockCall {
			let passedByCalls = ReadsFromAbove(
				graph: graph,
				own: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in ownPassedOnlyIfAvailableByCall[node].forEach(insert) },
				hidden: onlyIfAvailableHidden,
				followsEdge: followsEdge,
			).rows
			let passedByCallsAndTheirFills = if let fillRows {
				ReadsFromAbove(
					graph: graph,
					own: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in ownPassedOnlyIfAvailableByCall[node].forEach(insert) },
					hidden: onlyIfAvailableHidden,
					hiddenAtEdge: fillRows.hiddenFromCaller,
				).rows
			} else {
				passedByCalls
			}
			let receivedOnlyIfAvailableByCalls = ReadsFromAbove(
				graph: graph,
				own: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in ownReceivedOnlyIfAvailableByCall[node].forEach(insert) },
				hidden: onlyIfAvailableHidden,
				followsEdge: followsEdge,
			).rows
			let handedOnInLoops = receivesOfCallsHandedOnInLoops(of: graph, received: receivedOnlyIfAvailableByCalls, hidden: onlyIfAvailableHidden, followsEdge: followsEdge)
			publicMockCallRows = PublicMockCallReceiveRows(
				receivedOnlyIfAvailableByCalls: receivedOnlyIfAvailableByCalls,
				receivedOnlyIfAvailableByOthers: ReadsFromAbove(
					graph: graph,
					own: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in
						for property in ownOnlyIfAvailable[node] where !ownReceivedOnlyIfAvailableByCall[node].contains(property) {
							insert(property)
						}
						handedOnInLoops[node]?.forEach(insert)
					},
					hidden: onlyIfAvailableHidden,
					followsEdge: followsEdge,
				).rows,
				required: requiredRows,
				// Of a type that one route builds inside a `@Sendable` function and another outside every one, only the first
				// counts: each function that the type opens itself, with all that its calls pass, and no value it binds above.
				// The calls inside fills count too: the mock's code would capture what it hands them there.
				passedInsideSendableFunctions: ReadsFromAbove(
					graph: graph,
					own: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in
						for edge in graph.edgeIndices(from: node) where sendableFunctions.opensByEdge[edge].isSendable && !sendableFunctions.isCallEdge(edge, from: node, in: graph) {
							for property in passedByCallsAndTheirFills.columns(inRow: Int(graph.edgeTargets[edge])) where !onlyIfAvailableHidden.contains(property, inRow: node) && fillRows?.hiddenFromCaller.contains(property, inRow: edge) != true {
								insert(property)
							}
						}
					},
					hidden: onlyIfAvailableHidden,
					hiddenAtEdge: fillRows?.hiddenFromCaller,
				).rows,
				handedOnInLoops: handedOnInLoops.isEmpty ? nil : ReadsFromAbove(
					graph: graph,
					own: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in handedOnInLoops[node]?.forEach(insert) },
					hidden: onlyIfAvailableHidden,
					followsEdge: followsEdge,
				).rows,
			)
		} else {
			publicMockCallRows = nil
		}
		let onlyIfAvailableUnwrapped = BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in
			// Most nodes read nothing only if available, and gather no set of what they require.
			guard onlyIfAvailableUnwrappedIncludingRequired.wordCount(ofRow: node) > 0 else { return }
			let requiredUnwrapped = Set(requiredRows.columns(inRow: node).map { propertyFactsOfNodes.unwrapped[Int($0)] })
			for property in onlyIfAvailableUnwrappedIncludingRequired.columns(inRow: node) where !requiredUnwrapped.contains(property) {
				insert(property)
			}
		}
		// What orders siblings that read each other (`SiblingOrder.siblingGraph(of:receives:facts:)`): a fold more, over the same
		// edges and properties, in a world that reads a `Db??` as `Db?` and in no other.
		let onlyIfAvailableUnwrappedAsWritten: BitRows? = if readsSeveralOptionals {
			ReadsFromAbove(
				graph: graph,
				own: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in ownOnlyIfAvailableUnwrappedAsWritten[node].forEach(insert) },
				hidden: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in providesAFormRead(by: node, insert) },
				hiddenAtEdge: fillRows?.hiddenFromCaller,
			).rows
		} else {
			nil
		}
		// What a subtree requires through an alias received only if available that a scope in it declares: the alias's
		// fulfilling property, where a child's tree requires the alias, or requires through an alias a property of the
		// alias's label that the alias provides a form of, carried up until a scope declares its label. The second reads
		// what the children require through aliases, so the rows are found again until no alias joins them.
		// The rows' columns are only the properties a requirement through an alias can name: a seam call's own, and each
		// alias's fulfilling property, which is all the fixed point adds. A declaration hides the columns of its label, so
		// what a node hides costs the aliases of the labels it declares, never every property that shares a label.
		var aliasColumnProperties = Set(ownRequiredThroughAlias.joined())
		for childProperty in childProperties where childProperty.aliasFulfilling >= 0 {
			aliasColumnProperties.insert(childProperty.aliasFulfilling)
		}
		let propertyByAliasColumn = aliasColumnProperties.sorted()
		var aliasColumnOfProperty = [Int32: Int32]()
		var aliasColumnsByLabel = [Int32: [Int32]]()
		for (column, property) in propertyByAliasColumn.enumerated() {
			aliasColumnOfProperty[property] = Int32(column)
			aliasColumnsByLabel[propertyFactsOfNodes.labels[Int(property)], default: []].append(Int32(column))
		}
		var aliasHiddenColumnCount = 0
		let hiddenByDeclaredLabels = BitRows(rowCount: nodes.count, columnCount: propertyByAliasColumn.count) { node, insert in
			for property in declared[node] {
				for column in aliasColumnsByLabel[propertyFactsOfNodes.labels[Int(property)]] ?? [] {
					aliasHiddenColumnCount += 1
					insert(column)
				}
			}
		}
		func requiredAliasFulfillingRows() -> BitRows {
			let rows = ReadsFromAbove(
				graph: graph,
				// A requirement stops at the nearest declaration of its label, the scope's own included.
				own: BitRows(rowCount: nodes.count, columnCount: propertyByAliasColumn.count) { node, insert in
					for column in ownRequiredThroughAlias[node].compactMap({ aliasColumnOfProperty[$0] }) where !hiddenByDeclaredLabels.contains(column, inRow: node) {
						insert(column)
					}
				},
				hidden: hiddenByDeclaredLabels,
				followsEdge: followsEdge,
			).rows
			// Back to property IDs, in increasing order, as every other receive row holds them.
			return BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in
				for column in rows.columns(inRow: node) {
					insert(propertyByAliasColumn[Int(column)])
				}
			}
		}
		// By edge: one alias leaf is shared by every declaration of its scope, each of which requires it on its own.
		var aliasEdgesRequired = Set<Int>()
		// A world with no alias column, as a world of no seam call and no alias received only if available is, requires
		// nothing through an alias, and no alias joins: its rows are empty, with no fold.
		var requiredAliasFulfilling = propertyByAliasColumn.isEmpty ? BitRows(rowCount: nodes.count, space: propertySpace) { _, _ in } : requiredAliasFulfillingRows()
		var aliasJoined = !propertyByAliasColumn.isEmpty
		while aliasJoined {
			aliasJoined = false
			for (index, node) in nodes.enumerated() where node.key.leaf == .none {
				let childEdges = graph.edgeIndices(from: index).filter(followsEdge)
				let children = childEdges.map { Int(graph.edgeTargets[$0]) }
				for (aliasEdge, alias) in zip(childEdges, children) where nodes[alias].key.leaf == .alias && childProperties[alias].aliasFulfilling >= 0 && !aliasEdgesRequired.contains(aliasEdge) {
					let aliasProperty = nodeProperties[alias]
					let isRequired = children.contains { child in
						requiredRows.contains(aliasProperty, inRow: child)
							|| requiredAliasFulfilling.columns(inRow: child).contains { property in
								propertyFactsOfNodes.labels[Int(property)] == propertyFactsOfNodes.labels[Int(aliasProperty)] && propertyFactsOfNodes.provides(aliasProperty, aFormReadBy: property)
							}
					}
					if isRequired {
						aliasEdgesRequired.insert(aliasEdge)
						ownRequiredThroughAlias[index].append(childProperties[alias].aliasFulfilling)
						aliasJoined = true
					}
				}
			}
			if aliasJoined {
				requiredAliasFulfilling = requiredAliasFulfillingRows()
			}
		}
		let receives = TypeFactsReceives(received: received, required: requiredRows, requiredIncludingFills: requiredIncludingFillsRows, fillRows: fillRows, onlyIfAvailableUnwrapped: onlyIfAvailableUnwrapped, onlyIfAvailableUnwrappedAsWritten: onlyIfAvailableUnwrappedAsWritten, requiredAliasFulfilling: requiredAliasFulfilling, publicMockCallRows: publicMockCallRows)
		// The first position of each label in each run of a call's fill fields the world meets, by the world's label ID:
		// a fill of a call binds a label where its run's prefix holds it, so a call's fills ask one map, not a set each.
		var firstPositionByLabelByRun = [TypeFactsGraph.FillFieldRunKey: [Int32: Int]]()
		// What a call is forwarded, by the call’s node: its builder takes these, and a fill made inside that builder reads
		// one its place has no field for there, never the caller’s declaration of the same property.
		var forwardedByCall = [Int: (provided: Set<Int32>, formsRead: Set<Int32>)]()
		func forwarded(toCall node: Int) -> (provided: Set<Int32>, formsRead: Set<Int32>) {
			if let forwarded = forwardedByCall[node] {
				return forwarded
			} else {
				var forwarded = (provided: Set<Int32>(), formsRead: Set<Int32>())
				for dependency in nodes[node].scope.instantiable.dependencies where dependency.source == .forwarded {
					guard let property = ids.existingID(of: dependency.property) else { continue }
					// A forwarded lazy wrapper gives a read of its instance the instance.
					for given in [property, propertyFactsOfNodes.instances[Int(property)]] where given >= 0 {
						forwarded.provided.insert(given)
						forwarded.provided.formUnion(propertiesByUnwrapped[given] ?? [])
					}
					forwarded.formsRead.formUnion(propertiesByFormRead[property] ?? [])
				}
				forwardedByCall[node] = forwarded
				return forwarded
			}
		}
		// What the fills’ callers read, by the rows of what each fill’s tree requires and receives only if available
		// unwrapped: with `leavingOutForwarded`, none of what the call is forwarded. A read made only if available of what it
		// is forwarded is never the caller’s, so it is left out either way.
		func fillCallerReads(required requiredRows: BitRows, onlyIfAvailableUnwrapped: BitRows, leavingOutForwarded: Bool) -> (required: [[Int32]], onlyIfAvailableUnwrapped: [[Int32]]) {
			// A call that fills a place requires what each fill's tree requires that no field the fill binds provides: the
			// caller's declaration, which the caller builds before the call (`Scope.callerReads(of:child:)`).
			// Only the order of siblings reads it, as the tree orders a scope's children by what the call's generator receives.
			var fillCallerRequired = [[Int32]](repeating: [], count: nodes.count)
			// And what each fill's tree receives only if available that no field the fill binds provides, unwrapped: the tree
			// builds the caller's declaration before the call where no sibling waits on the call to build it, and otherwise
			// passes the read `nil` (`SiblingOrder.siblingGraph(of:receives:facts:)`'s `receivesLeftNil`).
			var fillCallerOnlyIfAvailableUnwrapped = [[Int32]](repeating: [], count: nodes.count)
			// A fill a call above every route to its call already takes is re-entered (`OrderedGraph.isReentered`): its tree reads
			// what that outer call's caller declares, outside the fill, never a sibling of the call inside it, so it orders none
			// (2.4.5's re-entered fill reads the enclosing fill's binding, whatever the call's siblings declare). Where every call
			// makes its own fills, that fill reads the nearest declaration above the call, which is built before it.
			for (edge, hole) in fillHoles where makesFillsAtEveryCall || !graph.isReentered(Int(edge)) {
				let source = TypeFactsGraph.source(ofEdge: Int(edge), in: graph)
				let forwarded = forwarded(toCall: source)
				// The type that owns the place declares what the fill builds, nearer than any declaration of the caller, so a read of
				// it in the fill's tree is never the caller's. A place that is a builder is read by a type the fill opens, once it is built.
				let labelBeingBuilt = ScopeGenerator.isBuilder(hole.property) ? nil : propertyFactsOfNodes.labels[Int(nodeProperties[Int(graph.edgeTargets[Int(edge)])])]
				// A public mock call's fill counts every label of its run's prefix as bound, but a label it binds without hiding the
				// fill's read of it from the caller (`TypeFactsReceives.hiddenFromCaller(atEdge:)`): a route to its place where a
				// level of the called mock takes the caller's value, as a seam call's fill leaves such a label out
				// (`fillCallerReadLabelsByEdge`). The caller builds that declaration before the call, as the tree does.
				if let run = TypeFactsGraph.fillFieldRun(of: hole, madeBy: nodes[source], calledType: builtTypes[source]) {
					let (key, placement, runs) = (run.key, run.placement, run.runs)
					let firstPositions = firstPositionByLabelByRun[key] ?? {
						var firstPositions = [Int32: Int]()
						for (position, field) in runs.internedRuns[placement.run].enumerated() {
							let label = ids.id(of: field.label)
							if firstPositions[label] == nil {
								firstPositions[label] = position
							}
						}
						firstPositionByLabelByRun[key] = firstPositions
						return firstPositions
					}()
					// The labels are gathered only once a property's label lies past the placement's prefix: a call's fills whose trees
					// read nothing from above would otherwise gather the call's labels once per fill.
					var callerReadLabels: Set<Int32>?
					func callerReads(_ label: Int32) -> Bool {
						let labels = callerReadLabels ?? {
							let hiddenLabels = Set(receives.hiddenFromCaller(atEdge: Int(edge)).map { propertyFactsOfNodes.labels[Int($0)] })
							return Set(receives.boundFromScopeStruct(atEdge: Int(edge)).map { propertyFactsOfNodes.labels[Int($0)] }).subtracting(hiddenLabels)
						}()
						callerReadLabels = labels
						return labels.contains(label)
					}
					func readsCaller(_ property: Int32) -> Bool {
						let label = propertyFactsOfNodes.labels[Int(property)]
						guard label != labelBeingBuilt else { return false }
						return (firstPositions[label] ?? Int.max) >= placement.count || callerReads(label)
					}
					// A field in another form than a required read's gives the read nothing, so the read is the caller's too, and the
					// caller builds the value before the call.
					func readsCallerPastAnotherForm(_ property: Int32) -> Bool {
						propertyFactsOfNodes.labels[Int(property)] != labelBeingBuilt && receives.fillRows?.bound.contains(property, inRow: Int(edge)) == false
					}
					for property in requiredRows.columns(inRow: Int(graph.edgeTargets[Int(edge)])) where !(leavingOutForwarded && forwarded.provided.contains(property)) && (readsCaller(property) || readsCallerPastAnotherForm(property)) {
						fillCallerRequired[source].append(property)
					}
					for property in onlyIfAvailableUnwrapped.columns(inRow: Int(graph.edgeTargets[Int(edge)])) where !forwarded.formsRead.contains(property) && readsCaller(property) {
						fillCallerOnlyIfAvailableUnwrapped[source].append(property)
					}
				} else {
					// A fill binds each field of its place but one bound from a parameter the seam defers, which it reads from the
					// caller's scope, as the fill channel's fields say (`fillFields`, below), and but one it reads of the caller's
					// scope on some route to its place, where a level of the place's case takes the caller's value
					// (`Scope.callerReads(of:child:)`'s `callerReadLabels`).
					let bindsDeferredFields = hole.innerSeamType != nil && nodes[source].scope.publicMockCall == nil
					let callerReadLabels = fillCallerReadLabelsByEdge[edge] ?? []
					var boundLabels = Set<Int32>(minimumCapacity: hole.fields.count + 1)
					if let labelBeingBuilt {
						boundLabels.insert(labelBeingBuilt)
					}
					for field in hole.fields where (!field.isDeferredParameter || bindsDeferredFields) && !callerReadLabels.contains(field.property.label) {
						boundLabels.insert(ids.id(ofLabel: field.property.label))
					}
					for property in requiredRows.columns(inRow: Int(graph.edgeTargets[Int(edge)])) where !(leavingOutForwarded && forwarded.provided.contains(property)) && !boundLabels.contains(propertyFactsOfNodes.labels[Int(property)]) {
						fillCallerRequired[source].append(property)
					}
					for property in onlyIfAvailableUnwrapped.columns(inRow: Int(graph.edgeTargets[Int(edge)])) where !forwarded.formsRead.contains(property) && !boundLabels.contains(propertyFactsOfNodes.labels[Int(property)]) {
						fillCallerOnlyIfAvailableUnwrapped[source].append(property)
					}
				}
			}
			return (fillCallerRequired, fillCallerOnlyIfAvailableUnwrapped)
		}
		// What orders each scope’s children: what they receive, and what the fills beneath them read of the scope; `nil` where
		// no fill reads anything of it.
		func siblingOrderReceives(leavingOutForwarded: Bool) -> TypeFactsReceives? {
			var reads = fillCallerReads(required: requiredRows, onlyIfAvailableUnwrapped: onlyIfAvailableUnwrapped, leavingOutForwarded: leavingOutForwarded)
			guard !reads.required.allSatisfy(\.isEmpty) || !reads.onlyIfAvailableUnwrapped.allSatisfy(\.isEmpty) else { return nil }
			// A call inside a fill's tree adds what its own fills' callers read to that tree, and so to what the outer call's caller
			// builds before the outer call (2.4.5's `Scope.callerReads(of:child:)` folds a nested call's fill reads into the outer
			// fill's tree): the rows are made again until no fill's caller reads more. The rows only grow, so this ends.
			func receivesAddingReads() -> TypeFactsReceives {
				TypeFactsGraph.receives(
					addingRequired: reads.required,
					addingOnlyIfAvailableUnwrapped: reads.onlyIfAvailableUnwrapped,
					to: receives,
					ownRequired: ownRequired,
					ownOnlyIfAvailableUnwrapped: ownOnlyIfAvailableUnwrapped,
					onlyIfAvailableRows: onlyIfAvailableRows,
					unwrapped: propertyFactsOfNodes.unwrapped,
					graph: graph,
					hidden: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in provided(by: node, insert) },
					hiddenFromOnlyIfAvailableUnwrapped: BitRows(rowCount: nodes.count, space: propertySpace) { node, insert in providesAFormRead(by: node, insert) },
					followsEdge: followsEdge,
				)
			}
			var siblingOrderReceives = receivesAddingReads()
			var readsOfNextRound = fillCallerReads(required: siblingOrderReceives.required, onlyIfAvailableUnwrapped: siblingOrderReceives.onlyIfAvailableUnwrapped, leavingOutForwarded: leavingOutForwarded)
			while readsOfNextRound.required != reads.required || readsOfNextRound.onlyIfAvailableUnwrapped != reads.onlyIfAvailableUnwrapped {
				reads = readsOfNextRound
				siblingOrderReceives = receivesAddingReads()
				readsOfNextRound = fillCallerReads(required: siblingOrderReceives.required, onlyIfAvailableUnwrapped: siblingOrderReceives.onlyIfAvailableUnwrapped, leavingOutForwarded: leavingOutForwarded)
			}
			return siblingOrderReceives
		}
		// In a finished app SafeDI 2.4.6 never took a read of what a call is forwarded for one of the caller’s.
		let receivesWithForwarded = siblingOrderReceives(leavingOutForwarded: !forMockGeneration)
		let isCallWithFillForwardedValue = forMockGeneration && receivesWithForwarded != nil && fillHoles.contains { edge, _ in
			nodes[TypeFactsGraph.source(ofEdge: Int(edge), in: graph)].scope.instantiable.dependencies.contains { $0.source == .forwarded }
		}
		let receivesWithoutForwarded = isCallWithFillForwardedValue ? siblingOrderReceives(leavingOutForwarded: true) : receivesWithForwarded
		let leavesOutForwarded = isCallWithFillForwardedValue
			? buildersOfCallsWhoseFillsReadForwardedValues(of: graph, fillHoles: fillHoles, sendableFunctions: sendableFunctions)
			: []
		let siblingOrderReceives = SiblingOrderReceives(
			receives: receivesWithForwarded ?? receives,
			receivesWithoutForwarded: receivesWithoutForwarded ?? receives,
			leavesOutForwarded: leavesOutForwarded,
		)
		let mockRootPins = mockRootPins.map { pins in
			TypeFactsGraph.pinningLabelsBoundInSeveralForms(pins, of: graph, receives: receives, onlyIfAvailable: onlyIfAvailableRows, properties: ids.propertyValues)
		}
		// A mock root's world, whose root is its first node, with the mock root's pins applied at the root's level: to what
		// the root's level receives, and to what orders its children, which adds what its calls' fills require.
		func applyingRootLevelPins(to receives: TypeFactsReceives) -> TypeFactsReceives? {
			guard let mockRootPins else { return nil }
			return TypeFactsGraph.rootLevelReceives(
				of: graph,
				pins: mockRootPins,
				edgeIsFill: edgeIsFill,
				receives: receives,
				onlyIfAvailable: onlyIfAvailableRows,
				onlyIfAvailableUnwrappedIncludingRequired: onlyIfAvailableUnwrappedIncludingRequired,
				ownOnlyIfAvailableReceives: ownOnlyIfAvailableReceives,
				properties: ids.propertyValues,
				unwrapped: propertyFactsOfNodes.unwrapped,
				hiddenExactly: { node, insert in
					provided(by: node, insert)
					providesAFormRead(by: node, insert)
				},
				hiddenUnwrapped: providesAFormRead,
			)
		}
		let rootLevelReceives = applyingRootLevelPins(to: receives)
		let rootLevelSiblingOrderReceives = (leavesOutForwarded.first == true ? receivesWithoutForwarded : receivesWithForwarded).flatMap(applyingRootLevelPins) ?? rootLevelReceives
		return ReceiveColumns(ownOnlyIfAvailable: ownOnlyIfAvailable, ownEscapingTypeColumn: ownEscapingTypeColumn, ownEscapingTypeOffsets: ownEscapingTypeOffsets, childProperties: childProperties, comparesForms: comparesForms, propertyFactsOfNodes: propertyFactsOfNodes, handedMemoByLabelByEdge: handedMemoByLabelByEdge, aliasHiddenColumnCount: aliasHiddenColumnCount, placesLeftNil: placesLeftNil, receives: receives, siblingOrderReceives: siblingOrderReceives, rootLevelReceives: rootLevelReceives, rootLevelSiblingOrderReceives: rootLevelSiblingOrderReceives, mockRootPins: mockRootPins)
	}

	/// Each fill edge's world IDs of what its fill binds, and of that what hides the fill's reads from the caller
	/// (`ScopeGenerator.FillStructBindings`): a seam call's fill's by each form its fields hold
	/// (`ScopeGenerator.FillStructBindingLabels`), a public mock call's by the generator's ID,
	/// which the world looks up by class, so that no world hashes the record's properties, which every world that reaches
	/// the call shares, again. A property no node reads or declares has no ID, and hides nothing. Each edge's IDs are
	/// gathered here, in edge order, before the rows are built, which then read only these.
	private static func fillStructBindingWorldIDs(
		byLabel labelsByEdge: [Int32: ScopeGenerator.FillStructBindingLabels],
		byGeneratorID bindingIDsByEdge: [Int32: ScopeRecord.FillStructBindingIDs],
		ids: inout TypeFactsWorldIDs,
	) -> (bound: [Int32: [Int32]], hiddenFromCaller: [Int32: [Int32]]) {
		var boundIDsByEdge = [Int32: [Int32]]()
		var hiddenFromCallerIDsByEdge = [Int32: [Int32]]()
		// Each form is looked up as the fill's fields hold it, not gathered by value first: the rows the IDs fill hold each
		// once however often it is listed, so a form two fields hold is only looked up twice.
		for (edge, labels) in labelsByEdge.sorted(by: { $0.key < $1.key }) {
			var boundIDs = [Int32]()
			var hiddenFromCallerIDs = [Int32]()
			// Each form is looked up once, for both lists.
			labels.forEachBoundForm { property, hidesFromCaller in
				if let id = ids.existingID(of: property) {
					boundIDs.append(id)
					if hidesFromCaller {
						hiddenFromCallerIDs.append(id)
					}
				}
			}
			boundIDsByEdge[edge] = boundIDs
			hiddenFromCallerIDsByEdge[edge] = hiddenFromCallerIDs
		}
		// A public mock's call's edges, no seam call's: each edge is one call's.
		for (edge, bindingIDs) in bindingIDsByEdge.sorted(by: { $0.key < $1.key }) {
			var boundIDs = [Int32]()
			for property in bindingIDs.bound {
				if let id = ids.existingID(of: property) {
					boundIDs.append(id)
				}
			}
			var hiddenFromCallerIDs = [Int32]()
			for property in bindingIDs.hiddenFromCaller {
				if let id = ids.existingID(of: property) {
					hiddenFromCallerIDs.append(id)
				}
			}
			boundIDsByEdge[edge] = boundIDs
			hiddenFromCallerIDsByEdge[edge] = hiddenFromCallerIDs
		}
		return (boundIDsByEdge, hiddenFromCallerIDsByEdge)
	}
}
