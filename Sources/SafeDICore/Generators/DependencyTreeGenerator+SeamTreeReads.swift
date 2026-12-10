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

extension DependencyTreeGenerator {
	/// What `seamRoot(of:reads:…)` reads of a seam's tree for the seam's parameters, the builder function names it names
	/// them apart from, and the escaping types of its signature, read from the per-type facts of the seam's root
	/// (`init(facts:instantiables:workObserver:)`), building no tree. Holds what it reads for as long as `seamRoot` runs.
	struct SeamTreeReads {
		/// The properties the tree requires of the seam's caller (`ScopeGenerator.requiredReceivedProperties`), the
		/// receives inside the fills of its seam calls among them.
		var requiredReceivedProperties: Set<Property>
		/// The properties the tree requires through `onlyIfAvailable` aliases
		/// (`ScopeGenerator.requiredAliasFulfillingProperties`).
		var requiredAliasFulfillingProperties: Set<Property>
		/// Every receive that leaves the seam (`receivers(in:of:instantiables:)`).
		var receivers: [SeamReceiver]
		/// The reads of the seam's parameters its tree makes, which decide a by-value pass-through's deferral and whether
		/// it is `@Sendable` (`receivers(in:of:instantiables:)`, or `ParameterReads(facts:)`). The facts' are folded each
		/// time they are asked, and `seamRoot` asks once, only for a seam with a by-value pass-through of a constant type,
		/// so a seam with none folds no label of its tree for them.
		var parameterReads: ParameterReads {
			makeParameterReads()
		}

		/// What `parameterReads` reads: the tree's, made with its receivers, or a fold of the facts.
		private var makeParameterReads: () -> ParameterReads
		/// The names the tree's declarations declare `@escaping` (`ScopeGenerator.typesDeclaredEscaping`).
		var typesDeclaredEscaping: Set<TypeDescription>
		/// Where the builder function names come from: the tree, walked when `seamRoot` asks for them (a seam that throws,
		/// or equals its own initializer, never asks, so a run walks the tree for them only where it would without this
		/// value), or the facts, which name them once.
		private var builderFunctionNameSource: BuilderFunctionNameSource

		/// Where `builderFunctionNames(includingHoleSites:)` reads its names.
		private enum BuilderFunctionNameSource {
			/// The names the facts give, with and without the hole sites' wrappers.
			case facts(includingHoleSites: Set<String>, excludingHoleSites: Set<String>)
		}

		/// What the facts of the seam's tree, `facts`, hold at its root, for each `FactsField`.
		/// - Parameter workObserver: Where the work of reading the parameters' labels is counted
		///   (`GenerationWork.Step.readingParameterLabelsOfFacts`): the run's observer where the pass proceeds with these
		///   reads, else none.
		///   - receiverRows: The receivers of the trees the module's seams share, which the walk of the receivers takes where
		///     it reaches one, or `nil` where no seams share a tree.
		init(facts: some SeamSignatureFacts, instantiables: [TypeDescription: Instantiable], receiverRows: SeamReceiverRows?, workObserver: TaskLocalFunction<@Sendable (GenerationWork) -> Void>?) {
			requiredReceivedProperties = facts.requiredReceivedPropertiesOfRoot
			requiredAliasFulfillingProperties = facts.requiredAliasFulfillingPropertiesOfRoot
			typesDeclaredEscaping = facts.typesDeclaredEscapingOfRoot
			receivers = facts.receiversOfRoot(instantiables: instantiables, rows: receiverRows)
			if receiverRows != nil, let observer = SeamReceiverRowsObservation.observer {
				let receiversOfWholeTree = facts.receiversOfRoot(instantiables: instantiables, rows: nil)
				observer(receivers.map { String(describing: $0) }, receiversOfWholeTree.map { String(describing: $0) })
			}
			makeParameterReads = {
				GenerationWork.$observer.withValueInItsOwnFrame(workObserver) {
					facts.parameterReadsOfRoot
				}
			}
			let names = facts.builderFunctionNamesOfRoot
			builderFunctionNameSource = .facts(includingHoleSites: names.includingHoleSites, excludingHoleSites: names.excludingHoleSites)
		}

		/// The name of every builder function the tree declares, the functions that build its hole sites' wrappers among
		/// them where `includingHoleSites` holds (`builderFunctionNamesOfProperties(in:includingHoleSites:)`).
		func builderFunctionNames(includingHoleSites: Bool) -> Set<String> {
			switch builderFunctionNameSource {
			case let .facts(namesIncludingHoleSites, namesExcludingHoleSites):
				includingHoleSites ? namesIncludingHoleSites : namesExcludingHoleSites
			}
		}
	}

	/// The receives that leave a seam, read from the per-type facts of its tree as `receivers(in:of:instantiables:)` reads
	/// them from the tree: each `@Received` dependency and each alias's fulfilling property that no declaration above the
	/// receiver provides on some path from the root, each declaration once, where the walk first reaches it. The graph has a
	/// node per declaration, not per path, so the walk goes by path, as the tree's does, threading what the declarations
	/// above provide. What a node provides, the receives it declares, and a nested seam call's tier, parameters and
	/// omissions are read from the node's own scope (`ConstructionScope`); a fill provides what the facts say it binds from
	/// its site's struct and does not read of the caller's scope on some route (`TypeFactsReceives.hiddenFromCaller(atEdge:)`,
	/// "A label a fill's case binds on only some routes leaves the seam" in `seam-hole-fills.md`). A path stops at a
	/// declaration of the cycle identity of one above it since the root or its fill (`TypeFactsGraph.cycleIDs`), as the
	/// tree closes a cycle there: the declaration's own receives are judged, and nothing beneath it. Lives only while the
	/// facts' `SeamTreeReads` is made.
	fileprivate struct FactsReceiversWalk {
		init(graph: some SeamTreeFoldInputs, instantiables: [TypeDescription: Instantiable], rows: SeamReceiverRows?) {
			let nodes = graph.graph.nodes
			let readsFromAbove = Self.readsFromAbove(of: graph, rows: rows)
			let handedMemoByLabelByFillEdge = graph.handedMemoByLabelByFillEdge
			let fillEdgesBuiltInSendableFunction = graph.fillEdgesBuiltInSendableFunction
			// The visits made, each projected to what its node's subtree reads from above, as the tree's walk projects its
			// frames (`ReceiversVisit`): two visits of one node that agree on those reads find the same receivers. The
			// projections are read once per node; both die with the walk.
			var visitsMade = Set<Visit>()
			var formsProvidingReadsByNode = [Int: (labels: Set<String>, forms: Set<Property>)]()
			var keptDeclarationIndices = [SeamReceiverDeclaration: Int]()
			// The receivers kept by the dense IDs of the declarations the rows hold.
			var keptIndicesByDeclarationID = [Int32: Int]()
			func keepRowReceiver(_ receiver: SeamReceiver, declarationID: Int32) {
				if let keptIndex = keptIndicesByDeclarationID[declarationID] {
					receivers[keptIndex].isFromReportedSeamCall = receivers[keptIndex].isFromReportedSeamCall && receiver.isFromReportedSeamCall
				} else {
					keptIndicesByDeclarationID[declarationID] = receivers.endIndex
					receivers.append(receiver)
				}
			}
			var framesToVisit = [Frame(node: 0, providedProperties: [], fillMemos: [:], cycleIdentitiesAbove: [], closesCycle: false)]
			while let frame = framesToVisit.popLast() {
				let node = nodes[frame.node]
				guard node.key.leaf == .none else { continue }
				let reads: (labels: Set<String>, forms: Set<Property>)
				if let cachedReads = formsProvidingReadsByNode[frame.node] {
					reads = cachedReads
				} else {
					reads = readsFromAbove.formsProvidingReads(of: frame.node)
					formsProvidingReadsByNode[frame.node] = reads
				}
				let visit = Visit(
					node: frame.node,
					closesCycle: frame.closesCycle,
					providedProperties: frame.providedProperties.filter(reads.forms.contains),
					fillMemos: frame.fillMemos.filter { reads.labels.contains($0.key) }.mapValues(\.edge),
				)
				guard visitsMade.insert(visit).inserted else { continue }
				// A shared declaration's tree is the same in every seam: its row holds what a walk of it finds.
				if !frame.closesCycle, let row = rows?.row(of: node.key) {
					func isProvidedAbove(_ property: Property) -> Bool {
						SeamReceiverRows.isProvided(property, by: frame.providedProperties)
					}
					if frame.fillMemos.isEmpty {
						for item in row.items where !isProvidedAbove(item.property) {
							keepRowReceiver(item.receiver, declarationID: item.declarationID)
						}
					} else {
						// A memo above that serves a receive provides it down to the first declaration between that hides the memo.
						var placedItems = [(place: Int32, item: SeamReceiverRows.Item)]()
						for item in row.items where !isProvidedAbove(item.property) {
							let place = frame.fillMemos[item.property.label]?.serves(item.property, reading: readsFromAbove) == true ? item.firstUnprovidedBeneathLabel : item.firstUnprovided
							if place >= 0 {
								placedItems.append((place, item))
							}
						}
						// A stable sort: two items of one place keep the row's order.
						for placedItem in placedItems.enumerated().sorted(by: { ($0.element.place, $0.offset) < ($1.element.place, $1.offset) }) {
							keepRowReceiver(placedItem.element.item.receiver, declarationID: placedItem.element.item.declarationID)
						}
					}
					continue
				}
				let scope = node.scope
				let instantiable = scope.instantiable
				// A scope that closes a cycle declares nothing for scopes beneath it, and has none.
				let ownProvidedProperties = (frame.closesCycle ? [] : scope.propertiesToDeclare).union(instantiable.forwardedReceivableProperties)
				func isProvided(_ property: Property, by providedProperties: Set<Property>) -> Bool {
					providedProperties.contains(property)
						|| (property.typeDescription.isOptional && providedProperties.contains(property.asUnwrappedProperty))
						|| frame.fillMemos[property.label]?.serves(property, reading: readsFromAbove) == true
				}
				func keep(_ receiver: SeamReceiver) {
					let declaration = SeamReceiverDeclaration(declaringType: receiver.declaringType, declarationLocation: receiver.declarationLocation, property: receiver.property)
					if let declarationID = rows?.declarationID(of: declaration) {
						keepRowReceiver(receiver, declarationID: declarationID)
					} else if let keptIndex = keptDeclarationIndices[declaration] {
						receivers[keptIndex].isFromReportedSeamCall = receivers[keptIndex].isFromReportedSeamCall && receiver.isFromReportedSeamCall
					} else {
						keptDeclarationIndices[declaration] = receivers.endIndex
						receivers.append(receiver)
					}
				}
				let seamCall = scope.seamCall
				let callsReportedSeam = seamCall?.unreachableTierIsReported ?? false
				let omittedByCall = seamCall.map { seamCall in
					Dictionary(grouping: seamCall.omittedParameters + seamCall.noTierParameters, by: \.property.label).compactMapValues(\.first)
				} ?? [:]
				let initializerAccess = DependencyTreeGenerator.parameterAccess(instantiable.effectiveInitializerAccess)
				let ownProvidedLabels = Set(ownProvidedProperties.map(\.label))
				for dependency in instantiable.dependencies {
					switch dependency.source {
					case .received:
						guard !isProvided(dependency.property, by: frame.providedProperties) else { continue }
						if let omitted = omittedByCall[dependency.property.label] {
							let noTierReceivers = omitted.receivers.isEmpty
								? [SeamReceiver(property: dependency.property, instantiable: instantiable, declarationLocation: dependency.declarationLocation, access: omitted.access, isFromReportedSeamCall: callsReportedSeam)]
								: omitted.receivers.map { SeamReceiver($0, moduleName: instantiables[$0.declaringType]?.moduleName, isFromReportedSeamCall: callsReportedSeam) }
							let nestedSeamCall = seamCall.map { seamCall in
								SeamSignature.NestedSeamCall(
									seamType: instantiable.concreteInstantiable,
									seamModuleName: seamCall.seamModuleName,
									tier: seamCall.tier,
									requirement: seamCall.requirement,
									callerModuleName: seamCall.callerModuleName,
									parameterTierAccess: seamCall.omittedParameters.contains { $0.property.label == dependency.property.label } ? omitted.tierAccess : nil,
									receivingTypes: noTierReceivers.map(\.declaringType).uniqued(),
								)
							}
							for var receiver in noTierReceivers {
								receiver.isNoTier = true
								receiver.noTierCallTier = seamCall?.tier
								receiver.nestedSeamCall = nestedSeamCall
								keep(receiver)
							}
						} else if let parameter = seamCall?.parameters.first(where: { $0.property == dependency.property }) {
							if parameter.receivers.isEmpty {
								keep(SeamReceiver(property: dependency.property, instantiable: instantiable, declarationLocation: dependency.declarationLocation, access: parameter.access, isFromReportedSeamCall: callsReportedSeam))
							} else {
								parameter.receivers.map { SeamReceiver($0, moduleName: instantiables[$0.declaringType]?.moduleName, isFromReportedSeamCall: callsReportedSeam) }.forEach(keep)
							}
						} else {
							keep(SeamReceiver(property: dependency.property, instantiable: instantiable, declarationLocation: dependency.declarationLocation, access: initializerAccess))
						}
					case let .aliased(fulfillingProperty, _, _):
						guard !isProvided(fulfillingProperty, by: frame.providedProperties.union(ownProvidedProperties)) else { continue }
						keep(SeamReceiver(property: fulfillingProperty, instantiable: instantiable, declarationLocation: dependency.declarationLocation, access: initializerAccess, aliasProperty: dependency.property))
					case .instantiated, .forwarded:
						continue
					}
				}
				guard !frame.closesCycle else { continue }
				let childProvidedProperties = frame.providedProperties.union(ownProvidedProperties)
				// A declaration of a label hides an enclosing fill's memo of it.
				let childFillMemos = frame.fillMemos.filter { !ownProvidedLabels.contains($0.key) }
				let childCycleIdentities = frame.cycleIdentitiesAbove.union([graph.cycleIDs[frame.node]])
				var fillHoles = scope.holeArguments.compactMap { holeArgument -> SeamSignature.Hole? in
					switch holeArgument {
					case let .fill(hole, _, _):
						hole
					case .passUp:
						nil
					}
				}.makeIterator()
				let firstFrameIndex = framesToVisit.endIndex
				for edge in graph.graph.edgeIndices(from: frame.node) {
					let child = Int(graph.graph.edgeTargets[edge])
					if graph.isFillEdge(edge), let hole = fillHoles.next() {
						// A fill's tree is a function of its own, whose stack starts at its root, and its child receives what the fill
						// binds from the site's struct beside what encloses the call.
						let fillProvidedProperties = graph.propertiesHiddenFromCaller(atEdge: edge)
						var fillMemos = childFillMemos
						let boundLabels = Set(fillProvidedProperties.map(\.label))
						for property in fillProvidedProperties {
							fillMemos[property.label] = nil
						}
						// A memo some route hands the fill through the levels on a carried route is bound in place of the place's field
						// (`Scope.Fill.labelsHandedAsMemo`): the facts' row holds the memo's value forms, and a column beside it, per fill
						// edge, the memo itself, with its deferral (`TypeFactsFill.handedMemoStart`).
						let handedMemoByLabel = handedMemoByLabelByFillEdge[edge] ?? [:]
						let fields = hole.fields.map { field in
							handedMemoByLabel[field.property.label].map { field.handedAsMemo($0) } ?? field
						}
						// A deferred field the fill binds at all, as the row says, it binds from the struct as the memo (`Scope`'s
						// `isBoundFromStruct`: an inner seam's, one a re-entering call hides, or one handed as a memo), but for a
						// `LazilyInstantiated` memo whose label the fill's tree reads inside a `@Sendable` function, which it binds by value
						// (`ScopeGenerator.fillDeferredLabelsReadInsideSendableFunction`), so it serves no wrapper's read.
						let labelsBoundByValue = Self.labels(
							among: Set(fields.filter { $0.deferral == .deferred(isSendable: false) && boundLabels.contains($0.property.label) }.map(\.property.label)),
							readInsideSendableFunctionBeneath: edge,
							of: graph,
							fillEdgesBuiltInSendableFunction: fillEdgesBuiltInSendableFunction,
						)
						for field in fields where boundLabels.contains(field.property.label) && field.isDeferredParameter && !(labelsBoundByValue.contains(field.property.label) && field.deferral != .deferred(isSendable: true)) {
							fillMemos[field.property.label, default: FillMemo(edge: edge, fulfiller: child, fields: [])].fields.append(field)
						}
						framesToVisit.append(Frame(node: child, providedProperties: childProvidedProperties.union(fillProvidedProperties), fillMemos: fillMemos, cycleIdentitiesAbove: [], closesCycle: false))
					} else {
						framesToVisit.append(Frame(node: child, providedProperties: childProvidedProperties, fillMemos: childFillMemos, cycleIdentitiesAbove: childCycleIdentities, closesCycle: childCycleIdentities.contains(graph.cycleIDs[child])))
					}
				}
				framesToVisit.reverseElements(from: firstFrameIndex)
			}
		}

		/// The receives that leave the seam, in the order the walk first reaches each declaration.
		private(set) var receivers = [SeamReceiver]()

		/// A node to visit on one path, with what the declarations above it on the path provide, the memos the nearest fills
		/// above it bind by label, where no declaration between hides them, the cycle identities of the declarations above
		/// it since the root or its fill, and whether it repeats one of them.
		private struct Frame {
			let node: Int
			let providedProperties: Set<Property>
			let fillMemos: [String: FillMemo]
			let cycleIdentitiesAbove: Set<Int32>
			let closesCycle: Bool
		}

		/// A visit made: a node, with its frame projected to what the node's subtree reads from above it.
		private struct Visit: Hashable {
			let node: Int
			let closesCycle: Bool
			let providedProperties: Set<Property>
			let fillMemos: [String: Int]
		}

		/// The fields of one label a fill binds from its site's struct as the memo of a deferred parameter, or as the memo
		/// some route hands it on a carried route, along the fill's edge, whose child is the fill's built type. They are the
		/// hole's fields, not its case's (`ScopeGenerator.caseFields(of:)`), which differ only where the case's places hold
		/// the label in different fields: a deferred parameter's on one route and a level's on another is a label the fill
		/// reads of the caller on some route, which the row leaves out (`TypeFactsReceives.hiddenFromCaller(atEdge:)`), and
		/// every place's deferred field of one label is the one parameter's.
		private struct FillMemo {
			let edge: Int
			let fulfiller: Int
			var fields: [SeamSignature.Hole.Field]

			/// Whether one of the memos serves a read of `property`, a `LazilyInstantiated` or `SendableLazilyInstantiated`,
			/// as `ScopeGenerator.fillBoundMemo(servingWrapperRead:)` decides: a memo of the read's own kind, of its instance,
			/// whose value the fill's tree reads.
			func serves(_ property: Property, reading readsFromAbove: ReadsOfSubtrees) -> Bool {
				guard let instance = property.asLazilyInstantiatedInstanceProperty else { return false }
				let deferral = SeamSignature.Parameter.Deferral.deferred(isSendable: property.propertyType == .sendableLazilyInstantiated)
				return fields.contains { field in
					field.deferral == deferral
						&& field.property.asUnwrappedProperty == instance.asUnwrappedProperty
						&& readsFromAbove.reads(field.property, beneath: fulfiller)
				}
			}
		}

		/// What each node's subtree receives from above it, along every edge, fills' included: the received properties and
		/// aliases' fulfilling properties of its declarations, less what each declaration provides to those beneath it and
		/// what a fill binds from its struct. It holds at least what the walk finds beneath the node on any path, which is
		/// what a visit's projection needs. Its rows live while the walk does.
		private struct ReadsOfSubtrees {
			let rows: BitRows
			let requests: [Property]
			let requestIDs: [Property: Int32]

			/// The labels the node's subtree reads from above it, and each form that would provide one of those reads.
			func formsProvidingReads(of node: Int) -> (labels: Set<String>, forms: Set<Property>) {
				var labels = Set<String>()
				var forms = Set<Property>()
				for request in rows.columns(inRow: node).map({ requests[Int($0)] }) {
					labels.insert(request.label)
					forms.insert(request)
					if request.typeDescription.isOptional {
						forms.insert(request.asUnwrappedProperty)
					}
				}
				return (labels, forms)
			}

			/// Whether the subtree of `node` receives `field` from above it, or its optional form. `field` is a deferred
			/// field, whose property is a by-value pass-through's (a seam defers a parameter only where its unwrapped type is
			/// a constant, `seamRoot`'s deferral in `DependencyTreeGenerator+SeamDriver.swift`, and a handed memo is one such
			/// field's, `FillDispatcher.memosHanded`), so it is never a wrapper whose instance `ScopeGenerator.reads(_:among:)`
			/// would also look for.
			func reads(_ field: Property, beneath node: Int) -> Bool {
				[field, field.asOptionalProperty].contains { form in
					requestIDs[form].map { rows.contains($0, inRow: node) } == true
				}
			}
		}

		/// The labels among `labels` that the tree of the fill along `fillEdge` reads inside a `@Sendable` function, where no
		/// declaration inside the tree hides them, as `ScopeGenerator.labelsReadInsideSendableFunction(among:)` finds them:
		/// a received dependency, or an alias's fulfilling property its own scope does not declare, at or beneath the target
		/// of an edge that opens a `@Sendable` function (`TypeFactsEdge.opens`), whose target a cycle made `@Sendable`
		/// (`TypeFactsGraph.buildsInSendableFunction`, `buildsTargetInSendableFunction(atEdge:)`), or a fill built in one
		/// (`TypeFactsFill.buildsInSendableFunction`, the tree's `ScopeGenerator.buildsInSendableFunction(ofFill:)`, among
		/// `fillEdgesBuiltInSendableFunction`), and a parameter a nested seam call takes `@Sendable`. The fill's own function
		/// is not one of those: what it binds is a local of it, and the tree starts at the fill's built child, inside a
		/// `@Sendable` function where that child's own builder function is one. The visits made die with the call.
		private static func labels(among labels: Set<String>, readInsideSendableFunctionBeneath fillEdge: Int, of graph: some SeamTreeFoldInputs, fillEdgesBuiltInSendableFunction: Set<Int32>) -> Set<String> {
			guard !labels.isEmpty else { return [] }
			typealias Visit = FillTreeVisit
			let fillOpens = graph.functionOpened(atEdge: fillEdge)
			var labelsRead = Set<String>()
			var visitsMade = Set<Visit>()
			var visitsToMake = [Visit(
				node: Int(graph.graph.edgeTargets[fillEdge]),
				isInsideSendableFunction: fillOpens == .sendableInstantiatorBuilder || fillOpens == .sendableLazyWrapper || graph.buildsInSendableFunction[Int(graph.graph.edgeTargets[fillEdge])],
				declaredLabels: [],
			)]
			while let visit = visitsToMake.popLast() {
				guard visitsMade.insert(visit).inserted else { continue }
				let node = graph.graph.nodes[visit.node]
				guard node.key.leaf == .none else { continue }
				let instantiable = node.scope.instantiable
				let ownLabels = Set(node.scope.propertiesToDeclare.union(instantiable.forwardedReceivableProperties).map(\.label)).intersection(labels)
				func recordRead(of label: String, insideSendableFunction: Bool) {
					if insideSendableFunction, labels.contains(label), !visit.declaredLabels.contains(label) {
						labelsRead.insert(label)
					}
				}
				// A nested seam's call reads a parameter it takes `@Sendable` inside a `@Sendable` autoclosure.
				for parameter in node.scope.seamCall?.parameters ?? [] where parameter.deferral == .deferred(isSendable: true) {
					recordRead(of: parameter.property.label, insideSendableFunction: true)
				}
				for dependency in instantiable.dependencies {
					switch dependency.source {
					case .received:
						recordRead(of: dependency.property.label, insideSendableFunction: visit.isInsideSendableFunction)
					case let .aliased(fulfillingProperty, _, _):
						// An alias that keeps its fulfilling property's label is not in scope where that property is read.
						if fulfillingProperty.label == dependency.property.label || !ownLabels.contains(fulfillingProperty.label) {
							recordRead(of: fulfillingProperty.label, insideSendableFunction: visit.isInsideSendableFunction)
						}
					case .instantiated, .forwarded:
						continue
					}
				}
				let childDeclaredLabels = visit.declaredLabels.union(ownLabels)
				for edge in graph.graph.edgeIndices(from: visit.node) {
					let fillBoundLabels = graph.isFillEdge(edge) ? Set(graph.propertiesHiddenFromCaller(atEdge: edge).map(\.label)).intersection(labels) : []
					visitsToMake.append(Visit(
						node: Int(graph.graph.edgeTargets[edge]),
						isInsideSendableFunction: visit.isInsideSendableFunction || graph.buildsTargetInSendableFunction(atEdge: edge) || fillEdgesBuiltInSendableFunction.contains(Int32(edge)),
						declaredLabels: childDeclaredLabels.union(fillBoundLabels),
					))
				}
			}
			return labelsRead
		}

		/// Where `rows` holds a node's row, what the row says its tree reads stands for the node's own reads, and its edges
		/// are not followed; a node only rows reach reads nothing here.
		private static func readsFromAbove(of graph: some SeamTreeFoldInputs, rows: SeamReceiverRows?) -> ReadsOfSubtrees {
			let nodes = graph.graph.nodes
			var requests = [Property]()
			var requestIDs = [Property: Int32]()
			func id(of property: Property) -> Int32 {
				if let id = requestIDs[property] {
					return id
				}
				let id = Int32(requests.count)
				requests.append(property)
				requestIDs[property] = id
				return id
			}
			var rowNodes = [Int]()
			let ownRequests = nodes.enumerated().map { index, node -> [Int32] in
				guard node.key.leaf == .none else { return [] }
				if let rows {
					if let row = rows.row(of: node.key) {
						rowNodes.append(index)
						return row.requests.map(id(of:))
					} else if rows.isInside(node.key) {
						return []
					}
				}
				return node.scope.instantiable.dependencies.compactMap { dependency in
					switch dependency.source {
					case .received:
						id(of: dependency.property)
					case let .aliased(fulfillingProperty, _, _):
						id(of: fulfillingProperty)
					case .instantiated, .forwarded:
						nil
					}
				}
			}
			/// Inserts the requests `properties` provide, each by itself or as the unwrapped form of an optional request.
			func insertRequests(providedBy properties: some Sequence<Property>, _ insert: (Int32) -> Void) {
				for property in properties {
					if let id = requestIDs[property] {
						insert(id)
					}
					if let id = requestIDs[property.asOptionalProperty] {
						insert(id)
					}
				}
			}
			let own = BitRows(rowCount: nodes.count, columnCount: requests.count) { node, insert in ownRequests[node].forEach(insert) }
			let hidden = BitRows(rowCount: nodes.count, columnCount: requests.count) { node, insert in
				guard nodes[node].key.leaf == .none else { return }
				insertRequests(providedBy: nodes[node].scope.propertiesToDeclare.union(nodes[node].scope.instantiable.forwardedReceivableProperties), insert)
			}
			let hiddenAtEdge = BitRows(rowCount: graph.graph.edgeCount, columnCount: requests.count) { edge, insert in
				insertRequests(providedBy: graph.propertiesHiddenFromCaller(atEdge: edge), insert)
			}
			var followsEdge = [Bool]()
			if !rowNodes.isEmpty {
				followsEdge = [Bool](repeating: true, count: graph.graph.edgeCount)
				for node in rowNodes {
					for edge in graph.graph.edgeIndices(from: node) {
						followsEdge[edge] = false
					}
				}
			}
			let readRows = ReadsFromAbove(graph: graph.graph, own: own, hidden: hidden, followsEdge: { followsEdge.isEmpty || followsEdge[$0] }, hiddenAtEdge: hiddenAtEdge).rows
			return ReadsOfSubtrees(rows: readRows, requests: requests, requestIDs: requestIDs)
		}
	}
}

/// What a test observes of the receivers of each seam whose walk takes the rows of the trees seams share
/// (`DependencyTreeGenerator.SeamReceiverRows`): on every signature pass, the receivers found with the rows and those a walk
/// of the whole tree finds, each spelled in full, which must be the same, in the same order. Only a test sets it; the
/// second walk is made for it alone.
public enum SeamReceiverRowsObservation {
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (_ receiversFromRows: [String], _ receiversOfWholeTree: [String]) -> Void>?
}

/// What a test observes of the fills the facts of a seam's own root draw (`TypeFactsGraph.drawnFills`): on every signature
/// pass of every seam, the keys of the fills drawn. Only a test sets it; the world it reads is built for it alone and counts
/// no work of the run's.
public enum SeamDrawnFillsObservation {
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (_ seam: String, _ drawnFillKeys: [String]) -> Void>?

	/// The keys of the fills `world` draws, each once, sorted.
	static func drawnFillKeys(of world: TypeFactsGraph) -> [String] {
		Set(world.drawnFills.fills.map { world.fillKeyTexts[Int(world.fills[Int($0)].key)] }).sorted()
	}
}

extension DependencyTreeGenerator.ParameterReads {
	/// The reads of the seam's parameters the facts of its tree, `graph`, hold, as `receivers(in:of:instantiables:)` finds
	/// them on the tree. Each label is one the world's own nodes read or bind, or one a site reads because nothing on a
	/// route to it binds it, so the work is the world's and never grows with the module's other declarations, whose labels
	/// the module's table holds (`GenerationWork.Step.readingParameterLabelsOfFacts`).
	/// - A receive, an alias's fulfilling label, a nested seam call's parameters and a cycle-closing scope's call, each
	///   where no scope enclosing it declares the label and no fill enclosing it binds the label from its site's struct,
	///   are the labels the root's subtree reads from above it (`ReadsBeneathFills`).
	/// - A hole's site reads every label none of the scopes enclosing it declares and no fill enclosing it binds: a hole
	///   that a route from the root reaches through no node binding the label (`readsAtSites(in:readsBeneathFills:)`).
	/// - A read inside a `@Sendable` function is a label the subtree beneath an edge that opens one reads from above it,
	///   which no node on the route to that edge binds (`labelsReadInsideSendableFunction(in:readsBeneathFills:)`), or a
	///   parameter a nested seam's call takes `@Sendable` (`labelsSeamCallsTakeSendable(in:readsBeneathFills:)`).
	init(facts graph: some SeamTreeFoldInputs) {
		self.init()
		let readsBeneathFills = ReadsBeneathFills(graph: graph)
		for column in readsBeneathFills.labels(of: 0) {
			labelsRead.insert(readsBeneathFills.text(of: column))
		}
		let readsAtSites = Self.readsAtSites(in: graph, readsBeneathFills: readsBeneathFills)
		labelsRead.formUnion(readsAtSites.boundLabelsRead)
		sitesReadEveryLabelExcept = readsAtSites.everyLabelExcept
		labelsReadInsideSendableFunction = Self.labelsReadInsideSendableFunction(in: graph, readsBeneathFills: readsBeneathFills)
		let labelsSeamCallsTakeSendable = Self.labelsSeamCallsTakeSendable(in: graph, readsBeneathFills: readsBeneathFills)
		labelsRead.formUnion(labelsSeamCallsTakeSendable)
		labelsReadInsideSendableFunction.formUnion(labelsSeamCallsTakeSendable)
	}

	/// The labels each node's subtree in `graph` reads from above it, as `TypeFactsWorld.labels(of:)` holds them, but with
	/// what each fill binds from its site's struct hidden along the fill's edge (`TypeFactsReceives.boundFromScopeStruct(atEdge:)`),
	/// as `receivers(in:of:instantiables:)` declares a fill's struct-bound labels (`ScopeGenerator.fillStructBoundLabels`).
	/// A fold of the graph's label IDs over the labels each node reads itself, as the graph's own reads take them: an
	/// alias its fulfilling label, a scope its property's label, its receives, and the fulfilling labels of its aliases of
	/// what it does not create. A call's reads of the caller for the fills it passes, which the graph's reads count at the
	/// call, are read here where the tree reads them, beneath the fill's edge, so the fill's struct hides them. Built once
	/// per facts value, it holds a row of label columns per node and one per edge, and dies with `ParameterReads(facts:)`.
	///
	/// A column is a label text the world's own nodes read or bind, or its fills bind from a site's struct, numbered here
	/// in node order, then edge order: never the graph's label table, whose IDs can be the module's, so that no width or
	/// walk here grows with the module's other declarations.
	private struct ReadsBeneathFills {
		init(graph: some SeamTreeFoldInputs) {
			var columnByText = [String: Int32]()
			var texts = [String]()
			func column(of text: String) -> Int32 {
				if let column = columnByText[text] {
					return column
				}
				let column = Int32(texts.count)
				columnByText[text] = column
				texts.append(text)
				return column
			}
			let nodes = graph.graph.nodes
			var ownColumns = [[Int32]]()
			var boundColumns = [[Int32]]()
			ownColumns.reserveCapacity(nodes.count)
			boundColumns.reserveCapacity(nodes.count)
			for index in nodes.indices {
				ownColumns.append(Self.ownLabels(of: nodes[index]).map(column(of:)))
				boundColumns.append(graph.boundLabels(ofNode: index).map(column(of:)))
			}
			var structBoundColumns = [[Int32]]()
			structBoundColumns.reserveCapacity(graph.graph.edgeCount)
			for edge in 0..<graph.graph.edgeCount {
				structBoundColumns.append(graph.propertiesBoundFromScopeStruct(atEdge: edge).map { column(of: $0.label) })
			}
			let columnCount = texts.count
			let own = BitRows(rowCount: nodes.count, columnCount: columnCount) { index, insert in
				ownColumns[index].forEach(insert)
			}
			let hidden = BitRows(rowCount: nodes.count, columnCount: columnCount) { index, insert in
				boundColumns[index].forEach(insert)
			}
			let hiddenAtEdge = BitRows(rowCount: graph.graph.edgeCount, columnCount: columnCount) { edge, insert in
				structBoundColumns[edge].forEach(insert)
			}
			GenerationWork.record(texts.count + own.columnCount + hidden.columnCount + hiddenAtEdge.columnCount, by: .sizingWorldFoldColumns)
			var columnIsBound = [Bool](repeating: false, count: columnCount)
			for columns in boundColumns + structBoundColumns {
				for column in columns {
					columnIsBound[Int(column)] = true
				}
			}
			self.texts = texts
			boundColumnsByNode = boundColumns
			boundLabelColumns = columnIsBound.indices.filter { columnIsBound[$0] }.map(Int32.init)
			self.hiddenAtEdge = hiddenAtEdge
			reads = ReadsFromAbove(graph: graph.graph, own: own, hidden: hidden, hiddenAtEdge: hiddenAtEdge)
		}

		/// The label columns `node`'s subtree reads from above it.
		func labels(of node: Int32) -> [Int32] {
			reads.rows.columns(inRow: Int(node))
		}

		/// The label columns `node`'s own declaration binds (`TypeFactsGraph.worldBindings(of:)`).
		func boundLabels(of node: Int) -> [Int32] {
			boundColumnsByNode[node]
		}

		/// The text of the label at `column`.
		func text(of column: Int32) -> String {
			texts[Int(column)]
		}

		/// The number of label columns: the labels the world's nodes read or bind and its fills bind from a site's struct.
		var columnCount: Int {
			texts.count
		}

		/// Whether the fill along `edge`, by its position among the graph's edges, binds the label at `column` from its
		/// site's struct.
		func edge(_ edge: Int, bindsFromScopeStruct column: Int32) -> Bool {
			hiddenAtEdge.contains(column, inRow: edge)
		}

		/// The labels a node's own declaration reads, as `TypeFactsGraph`'s own reads of it name them.
		private static func ownLabels(of node: TypeFactsDeclaration) -> [String] {
			switch node.key.leaf {
			case .alias:
				return node.aliasFulfillingProperty.map { [$0.label] } ?? []
			case .hole:
				return []
			case .none:
				break
			}
			var labels = [String]()
			if let property = node.property {
				labels.append(property.label)
			}
			let dependencies = node.scope.instantiable.dependencies
			var createdLabels = Set<String>()
			for dependency in dependencies {
				switch dependency.source {
				case .instantiated, .forwarded:
					createdLabels.insert(dependency.property.label)
				case .received, .aliased:
					break
				}
			}
			for dependency in dependencies {
				switch dependency.source {
				case .instantiated, .forwarded:
					break
				case .received:
					labels.append(dependency.property.label)
				case let .aliased(fulfillingProperty, _, _):
					if !createdLabels.contains(fulfillingProperty.label) {
						labels.append(fulfillingProperty.label)
					}
				}
			}
			return labels
		}

		/// Each label column some node binds or some fill binds from its site's struct, in column order: the only labels a
		/// route to a site can be closed to.
		let boundLabelColumns: [Int32]
		private let texts: [String]
		private let boundColumnsByNode: [[Int32]]
		private let reads: ReadsFromAbove
		private let hiddenAtEdge: BitRows
	}

	/// Each label a call of a nested seam in `graph`'s tree passes a parameter the called tier takes `@Sendable`
	/// (`SeamSignature.Parameter.deferral`), where no node on the route from the root to the call binds it and no fill on
	/// that route binds it from its site's struct: the called seam reads it inside a `@Sendable` function, wherever the
	/// tree calls it. The call's own bindings are its type's, which its parameters are not read beneath. Every edge is
	/// followed, a fill's and one that opens a function included, as `receivers(in:of:instantiables:)` visits every scope;
	/// a visit is a node with the labels the nodes and fills above it bind, of those its subtree reads from above, and the
	/// visits made die with the walk.
	private static func labelsSeamCallsTakeSendable(in graph: some SeamTreeFoldInputs, readsBeneathFills: ReadsBeneathFills) -> Set<String> {
		typealias Visit = BoundLabelsVisit
		var labels = Set<String>()
		var visits = Set<Visit>()
		var pending = [Visit(node: 0, boundLabels: [])]
		while let visit = pending.popLast() {
			guard visits.insert(visit).inserted else { continue }
			let declaration = graph.graph.nodes[Int(visit.node)]
			if declaration.key.leaf == .none, let seamCall = declaration.scope.seamCall {
				let boundLabelTexts = Set(visit.boundLabels.map(readsBeneathFills.text(of:)))
				for parameter in seamCall.parameters where parameter.deferral == .deferred(isSendable: true) && !boundLabelTexts.contains(parameter.property.label) {
					labels.insert(parameter.property.label)
				}
			}
			var boundLabels = visit.boundLabels
			boundLabels.formUnion(readsBeneathFills.boundLabels(of: Int(visit.node)))
			for edge in graph.graph.edgeIndices(from: Int(visit.node)) {
				let target = graph.graph.edgeTargets[edge]
				let labelsOfTarget = readsBeneathFills.labels(of: target)
				var targetBoundLabels = Set<Int32>()
				for label in labelsOfTarget where boundLabels.contains(label) || readsBeneathFills.edge(edge, bindsFromScopeStruct: label) {
					targetBoundLabels.insert(label)
				}
				pending.append(Visit(node: target, boundLabels: targetBoundLabels))
			}
		}
		return labels
	}

	/// What the hole sites in `graph` read: a site reads a label where a route from the root reaches it on which no node
	/// binds the label and no fill binds it from its site's struct. A label nothing binds is closed to no route, so a site
	/// reads it exactly where some route reaches a site at all, one walk for every such label; each label something binds
	/// takes a walk of its own. `boundLabelsRead` are the bound labels a site reads, and `everyLabelExcept`, where a site
	/// is reached, the bound labels none reads: a site reads every other label, the module's labels this world never holds
	/// among them, as the tree's sites read every parameter whose label no scope enclosing them declares. Each walk visits
	/// each node once, holds a set of the nodes visited, which dies with it, and counts the nodes it visits
	/// (`GenerationWork.Step.readingParameterLabelsOfFacts`).
	private static func readsAtSites(in graph: some SeamTreeFoldInputs, readsBeneathFills: ReadsBeneathFills) -> (boundLabelsRead: Set<String>, everyLabelExcept: Set<String>?) {
		var work = readsBeneathFills.columnCount
		defer {
			GenerationWork.record(work, by: .readingParameterLabelsOfFacts)
		}
		guard graph.holdsHoleBeneathRoot else { return ([], nil) }
		/// Whether a route from the root reaches a site with no node binding the label at `column`, or, where `column` is
		/// `nil`, with nothing closed.
		func reachesSite(closedTo column: Int32?) -> Bool {
			var visited: Set = [0]
			var pending = [0]
			while let node = pending.popLast() {
				work += 1
				if let column {
					guard !readsBeneathFills.boundLabels(of: node).contains(column) else { continue }
				}
				for edge in graph.graph.edgeIndices(from: node) {
					let target = Int(graph.graph.edgeTargets[edge])
					if let column {
						guard !readsBeneathFills.edge(edge, bindsFromScopeStruct: column) else { continue }
					}
					if TypeFactsGraph.kind(of: graph.graph.nodes[target]) == .hole {
						return true
					} else if visited.insert(target).inserted {
						pending.append(target)
					}
				}
			}
			return false
		}
		guard reachesSite(closedTo: nil) else { return ([], nil) }
		var boundLabelsRead = Set<String>()
		var boundLabelsUnread = Set<String>()
		for column in readsBeneathFills.boundLabelColumns {
			if reachesSite(closedTo: column) {
				boundLabelsRead.insert(readsBeneathFills.text(of: column))
			} else {
				boundLabelsUnread.insert(readsBeneathFills.text(of: column))
			}
		}
		return (boundLabelsRead, boundLabelsUnread)
	}

	/// Each label `graph`'s tree reads inside a `@Sendable` function: one its subtree beneath an edge that opens such a
	/// function (`TypeFactsEdge.opens`), or whose target a cycle made `@Sendable` (`buildsTargetInSendableFunction(atEdge:)`,
	/// as the tree counts a child's `ScopeGenerator.buildsInSendableFunction`), reads from above it, where no node on the
	/// route from the root to the edge binds it and, for a fill's edge, the fill does not bind it from its site's struct. A route is walked only in plain code:
	/// beneath such an edge, what the subtree reads from above it already holds every read beneath. A fill that is no
	/// `@Sendable` function is not entered: the call hands it what its tree reads from the caller's scope where the call
	/// is, in plain code (`ScopeGenerator.FillCallerReads`). A visit is a node with the labels the nodes above it bind, of
	/// those its subtree reads from above, which alone decide a read beneath it; the visits made die with the walk.
	private static func labelsReadInsideSendableFunction(in graph: some SeamTreeFoldInputs, readsBeneathFills: ReadsBeneathFills) -> Set<String> {
		typealias Visit = BoundLabelsVisit
		let fillEdgesBuiltInSendableFunction = graph.fillEdgesBuiltInSendableFunction
		var labels = Set<String>()
		var visits = Set<Visit>()
		var pending = [Visit(node: 0, boundLabels: [])]
		while let visit = pending.popLast() {
			guard visits.insert(visit).inserted else { continue }
			var boundLabels = visit.boundLabels
			boundLabels.formUnion(readsBeneathFills.boundLabels(of: Int(visit.node)))
			for edge in graph.graph.edgeIndices(from: Int(visit.node)) {
				let target = graph.graph.edgeTargets[edge]
				let labelsOfTarget = readsBeneathFills.labels(of: target)
				// A fill builds its tree in a `@Sendable` function where its place is built in one (`Hole.isSendable`, which
				// the edge opens), and also where a `@Sendable` function that does not enclose the fill refers to it, as a call
				// inside a `SendableInstantiator`'s builder that builds the seam again and passes the fill on
				// (`TypeFactsFill.buildsInSendableFunction`, the tree's `ScopeGenerator.buildsInSendableFunction(ofFill:)`).
				if graph.buildsTargetInSendableFunction(atEdge: edge) || fillEdgesBuiltInSendableFunction.contains(Int32(edge)) {
					for label in labelsOfTarget where !boundLabels.contains(label) && !readsBeneathFills.edge(edge, bindsFromScopeStruct: label) {
						labels.insert(readsBeneathFills.text(of: label))
					}
				} else if !graph.isFillEdge(edge) {
					pending.append(Visit(node: target, boundLabels: boundLabels.intersection(labelsOfTarget)))
				}
			}
		}
		return labels
	}
}

extension SeamTreeFoldInputs {
	/// Whether the edge's target is built in a `@Sendable` builder function of its own, so that its own reads and every
	/// read beneath it are made inside one, as the tree's walks count a child's `ScopeGenerator.buildsInSendableFunction`:
	/// the edge opens a `@Sendable` function, or a cycle closed beneath the target from inside a `@Sendable` function
	/// that does not enclose it made the target's function `@Sendable` (`buildsInSendableFunction`, by node).
	fileprivate func buildsTargetInSendableFunction(atEdge edge: Int) -> Bool {
		functionOpened(atEdge: edge).isSendableFunction || buildsInSendableFunction[Int(graph.edgeTargets[edge])]
	}
}

extension TypeFactsFunctionOpened {
	/// Whether the function the edge opens is `@Sendable`.
	fileprivate var isSendableFunction: Bool {
		switch self {
		case .none, .instantiatorBuilder:
			false
		case .sendableInstantiatorBuilder, .sendableLazyWrapper, .otherSendableFunction:
			true
		}
	}
}

/// What a seam's signature reads of the facts of its tree, at its root, read by
/// `DependencyTreeGenerator.SeamTreeReads.init(facts:instantiables:workObserver:)`.
protocol SeamSignatureFacts {
	/// The properties the tree requires of the seam's caller, the receives inside the fills of its seam calls among them.
	var requiredReceivedPropertiesOfRoot: Set<Property> { get }
	/// The properties the tree requires through `onlyIfAvailable` aliases.
	var requiredAliasFulfillingPropertiesOfRoot: Set<Property> { get }
	/// The names the tree's declarations declare `@escaping`, a fill's excluded.
	var typesDeclaredEscapingOfRoot: Set<TypeDescription> { get }
	/// Every receive that leaves the seam, each declaration once, where a walk from the root first reaches it.
	/// `rows` holds the receivers of the trees seams share, or is `nil` where none share one.
	func receiversOfRoot(instantiables: [TypeDescription: Instantiable], rows: DependencyTreeGenerator.SeamReceiverRows?) -> [DependencyTreeGenerator.SeamReceiver]
	/// The reads of the seam's parameters the tree makes.
	var parameterReadsOfRoot: DependencyTreeGenerator.ParameterReads { get }
	/// The name of every builder function the tree declares, with and without the functions that build its hole sites'
	/// wrappers.
	var builderFunctionNamesOfRoot: (includingHoleSites: Set<String>, excludingHoleSites: Set<String>) { get }
}

extension SeamTreeFoldInputs {
	/// Every receive that leaves the seam, each declaration once, where a walk from the root first reaches it.
	func receiversFolded(instantiables: [TypeDescription: Instantiable], rows: DependencyTreeGenerator.SeamReceiverRows?) -> [DependencyTreeGenerator.SeamReceiver] {
		DependencyTreeGenerator.FactsReceiversWalk(graph: self, instantiables: instantiables, rows: rows).receivers
	}
}

extension TypeFactsGraph {
	/// The builder function names of the declarations the root reaches, as the tree's walk names them: every
	/// declaration built as a property, a fill's among them, since a call's fills are its generator's children, and its
	/// hole sites only where they are counted. The set of declarations visited dies with the walk.
	var builderFunctionNamesOfRoot: (includingHoleSites: Set<String>, excludingHoleSites: Set<String>) {
		var includingHoleSites = Set<String>()
		var excludingHoleSites = Set<String>()
		let nodes = graph.nodes
		var visited = [Bool](repeating: false, count: nodes.count)
		visited[0] = true
		var nodesToVisit = [0]
		while let node = nodesToVisit.popLast() {
			if let property = nodes[node].property {
				let name = ScopeGenerator.functionName(toBuildPropertyNamed: property.label)
				includingHoleSites.insert(name)
				switch nodes[node].key.leaf {
				case .none, .alias:
					excludingHoleSites.insert(name)
				case .hole:
					break
				}
			}
			for edge in graph.edgeIndices(from: node) where !visited[Int(edgeFacts[edge].child)] {
				let child = Int(edgeFacts[edge].child)
				visited[child] = true
				nodesToVisit.append(child)
			}
		}
		return (includingHoleSites, excludingHoleSites)
	}
}

/// A visit of a fill's tree in the walk of the labels it reads inside a `@Sendable` function: a node, whether it is built
/// inside one, and the labels the nodes above it inside the fill declare.
private struct FillTreeVisit: Hashable {
	let node: Int
	let isInsideSendableFunction: Bool
	let declaredLabels: Set<String>
}

/// A visit of a seam's tree in a walk of what its subtree reads from above: a node with the labels the nodes above it bind,
/// of those its subtree reads from above.
private struct BoundLabelsVisit: Hashable {
	let node: Int32
	let boundLabels: Set<Int32>
}
