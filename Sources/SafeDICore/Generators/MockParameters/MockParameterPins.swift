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

/// The receives only if available that a mock passes `nil`, as production does, because a required receive of their label
/// on the way from the mocked type to them, on their own type or beneath it reads the one declaration both read in a form
/// they cannot take (`TypeFactsMockRootPins`). Such a receive leaves nothing to `mock()`: it neither adds a parameter nor
/// sets another parameter's name apart.
///
/// Every row is keyed by a declaration, never by a root. A column is a receive only if available, or a required receive's
/// read set, of a label that some required receive of the module can pin, so a module whose labels have one form each
/// folds nothing. The four folds follow each edge once, and a root reads the rows of itself and of its children. Where a fill
/// requires a label that a receive outside the fills leaves unpinned, three more folds, each over every edge once, say what
/// `mock()` offers for it all the same. What a required receive pins is kept as what it leaves (`Pins`), so judging it grows
/// with the forms one label is received in, never with their square.
struct MockParameterPins {
	/// - Parameters:
	///   - receives: What each declaration's tree receives from above it, by the positions of `properties`.
	///   - declaredProperties: What a declaration's type declares for its tree.
	init(graph: OrderedGraph<TypeFactsDeclaration>, roots: [Int], edgeIsFill: [Bool], receives receivesFromAbove: TypeFactsReceives, properties: [Property], declaredProperties: (TypeFactsDeclaration) -> [Property]) {
		let nodes = graph.nodes
		let reads = nodes.map { node in
			node.key.leaf == .none ? DependencyTreeGenerator.mockRootPinReads(of: node.scope) : (required: [], onlyIfAvailable: [], declaredProperties: [], declaredLabels: [])
		}

		// The required read sets and the receives only if available of each label, each once.
		var required = [RequiredReceive]()
		var requiredByReceive = [RequiredReceive: Int32]()
		var receives = [Receive]()
		var receivesByReceive = [Receive: Int32]()
		var ownRequired = reads.map { read in
			read.required.map { receive -> Int32 in
				let requiredReceive = RequiredReceive(label: receive.label, propertiesRead: receive.propertiesRead)
				guard let id = requiredByReceive[requiredReceive] else {
					let id = Int32(required.count)
					required.append(requiredReceive)
					requiredByReceive[requiredReceive] = id
					return id
				}
				return id
			}
		}
		var ownReceives = reads.map { read in
			read.onlyIfAvailable.map { receive -> Int32 in
				let ownReceive = Receive(property: receive.property, propertiesRead: DependencyTreeGenerator.propertiesRead(byReceiveOf: receive.dependency))
				guard let id = receivesByReceive[ownReceive] else {
					let id = Int32(receives.count)
					receives.append(ownReceive)
					receivesByReceive[ownReceive] = id
					return id
				}
				return id
			}
		}
		// Numbered by label, so that a declaration hides the receives of its label as one range.
		let requiredByLabel = Self.numberByLabel(&required, own: &ownRequired, label: \.label)
		let receivesByLabel = Self.numberByLabel(&receives, own: &ownReceives, label: \.property.label)
		let pins = Pins(required: required, receives: receives, receivesByLabel: receivesByLabel)
		// The labels that some declaration hides a receive only if available of, whichever forms the mock binds of them.
		let labelsHiddenByDeclarations = Set(Set(reads.lazy.flatMap(\.declaredProperties)).lazy.filter { property in
			pins.hidesAny(of: receivesByLabel[property.label] ?? 0..<0, declaring: property)
		}.map(\.label))
		let pinnableLabels = labelsHiddenByDeclarations.union(required.indices.lazy.filter { pins.pinsAny(Int32($0)) }.map { required[$0].label })
		ownRequired = ownRequired.map { $0.filter(pins.pinsAny) }
		ownReceives = ownReceives.map { $0.filter { pinnableLabels.contains(receives[Int($0)].property.label) } }

		// The children a root promotes are built above the mocked type, so nothing of the mocked type pins in their trees.
		var promotedChildren = [Int: [Int]]()
		var followsEdge = edgeIsFill.map { !$0 }
		for root in roots where promotedChildren[root] == nil {
			let instantiated = Set(nodes[root].scope.instantiable.dependencies.compactMap { $0.source.isInstantiated ? $0.property : nil })
			var promoted = [Int]()
			for edge in graph.edgeIndices(from: root) where followsEdge[edge] {
				let target = Int(graph.edgeTargets[edge])
				if let property = nodes[target].property, nodes[target].key.leaf == .none, !instantiated.contains(property) {
					promoted.append(target)
					followsEdge[edge] = false
				}
			}
			promotedChildren[root] = promoted
		}

		// What each declaration's tree requires, back to a declaration of each label.
		let requiredRows = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: nodes.count, columnCount: required.count) { node, insert in ownRequired[node].forEach(insert) },
			hidden: BitRows.ofRanges(rowCount: nodes.count, columnCount: required.count) { node, insert in
				for label in reads[node].declaredLabels where pinnableLabels.contains(label) {
					requiredByLabel[label].map(insert)
				}
			},
			followsEdge: { followsEdge[$0] },
		).rowsCountedForMockParameters
		// What no required receive on the receiving type or beneath it pins of the type's own.
		func unpinnedOwnReceives(of node: Int) -> [Int32] {
			guard !ownReceives[node].isEmpty else { return [] }
			let requiredBeneath = graph.edgeIndices(from: node).lazy.filter { followsEdge[$0] }.flatMap { requiredRows.columns(inRow: Int(graph.edgeTargets[$0])) }
			let pinned = pins.pinned(by: ownRequired[node] + requiredBeneath)
			return ownReceives[node].filter { !pinned.contains($0) }
		}
		// The same, back to the root.
		let unpinnedRows = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: nodes.count, columnCount: receives.count) { node, insert in unpinnedOwnReceives(of: node).forEach(insert) },
			hidden: BitRows.ofRanges(rowCount: nodes.count, columnCount: receives.count) { node, insert in
				for label in reads[node].declaredLabels where pinnableLabels.contains(label) {
					receivesByLabel[label].map(insert)
				}
				for requiredReceive in ownRequired[node] {
					pins.receives(pinnedBy: requiredReceive).forEach(insert)
				}
			},
			followsEdge: { followsEdge[$0] },
		).rowsCountedForMockParameters

		// What a declaration built as a pinnable label receives of that label only if available, in a form it is not.
		var receivesBeneathOwnLabel = [Int: [Int32]]()
		for (node, declaration) in nodes.enumerated() where declaration.key.leaf == .none {
			guard let label = declaration.property?.label, pinnableLabels.contains(label) else { continue }
			let requiredProperties = Set(receivesFromAbove.required.columns(inRow: node))
			let received = receivesFromAbove.received.columns(inRow: node).filter { properties[Int($0)].label == label && !requiredProperties.contains($0) }
			if !received.isEmpty {
				receivesBeneathOwnLabel[node] = received
			}
		}
		let columnsBeneathOwnLabel = Set(receivesBeneathOwnLabel.values.joined()).sorted()
		let beneathOwnLabelRows: BitRows? = if columnsBeneathOwnLabel.isEmpty {
			nil
		} else {
			{
				let space = BitColumnSpace(ids: columnsBeneathOwnLabel)
				// A receive only if available reads a declaration of any of its forms.
				var columnsByFormRead = [Property: [Int32]]()
				for column in columnsBeneathOwnLabel {
					for form in Self.formsThatHide(properties[Int(column)]) {
						columnsByFormRead[form, default: []].append(column)
					}
				}
				return ReadsFromAbove(
					graph: graph,
					own: BitRows(rowCount: nodes.count, space: space) { node, insert in
						receivesBeneathOwnLabel[node]?.forEach(insert)
					},
					hidden: BitRows(rowCount: nodes.count, space: space) { node, insert in
						guard nodes[node].key.leaf == .none else { return }
						for property in declaredProperties(nodes[node]) {
							columnsByFormRead[property]?.forEach(insert)
						}
					},
					followsEdge: { !edgeIsFill[$0] },
				).rowsCountedForMockParameters
			}()
		}

		var rootLevels = [Int: RootLevel]()
		for root in pinnableLabels.isEmpty ? [] : roots {
			guard rootLevels[root] == nil else { continue }
			let labels = Self.labelsBoundInSeveralForms(byRootAt: root, among: pinnableLabels, graph: graph, receives: receivesFromAbove, properties: properties)
				.union(labelsHiddenByDeclarations)
			guard !labels.isEmpty else { continue }
			/// What `node` receives only if available, of the labels the root binds in several forms.
			func received(by node: Int) -> [Int32] {
				let received = receivesFromAbove.received.columns(inRow: node)
				GenerationWork.record(received.count, by: .workingOutMockParameters)
				return received.filter { labels.contains(properties[Int($0)].label) && !receivesFromAbove.required.contains($0, inRow: node) }
			}
			let ownReceivesRead = Set(unpinnedOwnReceives(of: root).map { receives[Int($0)].property })
			let pinnedByRoot = pins.pinned(by: ownRequired[root])
			let declaredByRoot = Set(declaredProperties(nodes[root]))
			var level = RootLevel()
			var read = ownReceivesRead
			for edge in graph.edgeIndices(from: root) where !edgeIsFill[edge] {
				let child = Int(graph.edgeTargets[edge])
				let receivedByChild = received(by: child)
				guard !receivedByChild.isEmpty else { continue }
				let isPromoted = promotedChildren[root]?.contains(child) == true
				let unpinned = nodes[child].key.leaf == .alias
					? ownReceivesRead
					: Set(unpinnedRows.columns(inRow: child).filter { isPromoted || !pinnedByRoot.contains($0) }.map { receives[Int($0)].property })
				let beneathOwnLabel = Set(beneathOwnLabelRows?.columns(inRow: child) ?? [])
				for column in receivedByChild {
					let property = properties[Int(column)]
					// A receive of a label the root declares reads the root's own declaration in the trees of the root's own children, or
					// nothing.
					if !isPromoted, nodes[child].key.leaf == .none, reads[root].declaredLabels.contains(property.label) {
						if Self.formsThatHide(property).isDisjoint(with: declaredByRoot), !beneathOwnLabel.contains(column) {
							level.passedNilByChild[child, default: []].insert(column)
						}
					} else if unpinned.contains(property) {
						if Self.formsThatHide(property).isDisjoint(with: declaredByRoot) {
							read.insert(property)
						}
					} else if !beneathOwnLabel.contains(column) {
						level.passedNilByChild[child, default: []].insert(column)
					}
				}
			}
			let receivedByRoot = received(by: root).map { properties[Int($0)] }
			level.passedNil = Set(receivedByRoot.lazy.filter { !read.contains($0) }.map(\.asUnwrappedProperty))
				.subtracting(receivedByRoot.lazy.filter { read.contains($0) }.map(\.asUnwrappedProperty))
			rootLevels[root] = level
		}

		// A fill reads a value that every other receiver is passed `nil` for, unless a required receive of a type above the
		// fill pins it. As in 2.4.6, that receive pins only where some receiver of the value isn't pinned by its own type or
		// what is beneath it. What the fills of the calls beneath each declaration read from above it, of what some root's
		// level passes `nil`:
		let propertiesPassedNil = rootLevels.values.reduce(into: Set<Property>()) { $0.formUnion($1.passedNil) }
		if !propertiesPassedNil.isEmpty {
			let readByFillAtEdge = edgeIsFill.indices.reduce(into: [Int: [Int32]]()) { readByFillAtEdge, edge in
				guard edgeIsFill[edge] else { return }
				let received = receivesFromAbove.receivedIncludingFills(inRow: Int(graph.edgeTargets[edge]))
				GenerationWork.record(received.count, by: .workingOutMockParameters)
				let hidden = Set(receivesFromAbove.hiddenFromCaller(atEdge: edge))
				let read = received.filter { propertiesPassedNil.contains(properties[Int($0)].asUnwrappedProperty) && !hidden.contains($0) }
				if !read.isEmpty {
					readByFillAtEdge[edge] = read
				}
			}
			let space = BitColumnSpace(ids: Set(readByFillAtEdge.values.joined()).sorted())
			var columnsByFormRead = [Property: [Int32]]()
			var columnByProperty = [Property: Int32]()
			var columnsByLabel = [String: [(column: Int32, receives: [Int32])]]()
			let receivesByProperty = Dictionary(grouping: receives.indices.map(Int32.init), by: { receives[Int($0)].property })
			for column in space.ids {
				let property = properties[Int(column)]
				columnByProperty[property] = column
				columnsByLabel[property.label, default: []].append((column, receivesByProperty[property] ?? []))
				for form in Self.formsThatHide(property) {
					columnsByFormRead[form, default: []].append(column)
				}
			}
			let declared = BitRows(rowCount: nodes.count, space: space) { node, insert in
				guard nodes[node].key.leaf == .none else { return }
				for property in declaredProperties(nodes[node]) {
					columnsByFormRead[property]?.forEach(insert)
				}
			}
			func foldedOutsideFills(_ own: (Int) -> [Int32], hidden: BitRows) -> BitRows {
				ReadsFromAbove(
					graph: graph,
					own: BitRows(rowCount: nodes.count, space: space) { node, insert in
						own(node).filter { !hidden.contains($0, inRow: node) }.forEach(insert)
					},
					hidden: hidden,
					followsEdge: { !edgeIsFill[$0] },
				).rowsCountedForMockParameters
			}
			func readByFills(ofCallAt node: Int) -> [Int32] {
				graph.edgeIndices(from: node).flatMap { readByFillAtEdge[$0] ?? [] }
			}
			let readByFillsRows = foldedOutsideFills(readByFills(ofCallAt:), hidden: declared)
			let unpinnedReadByFillsRows = foldedOutsideFills(readByFills(ofCallAt:), hidden: BitRows(rowCount: nodes.count, space: space) { node, insert in
				declared.columns(inRow: node).forEach(insert)
				let pinned = pins.pinned(by: ownRequired[node])
				for label in Set(ownRequired[node].map { required[Int($0)].label }) {
					for readByFills in columnsByLabel[label] ?? [] where !readByFills.receives.isEmpty && readByFills.receives.allSatisfy(pinned.contains) {
						insert(readByFills.column)
					}
				}
			})
			let pinnableFromAboveRows = foldedOutsideFills({ node in
				unpinnedOwnReceives(of: node).compactMap { columnByProperty[receives[Int($0)].property] }
			}, hidden: declared)
			for (root, var level) in rootLevels where !level.passedNil.isEmpty {
				let pinnableFromAbove = Set(pinnableFromAboveRows.columns(inRow: root))
				let read = unpinnedReadByFillsRows.columns(inRow: root) + readByFillsRows.columns(inRow: root).filter { !pinnableFromAbove.contains($0) }
				level.passedNil.subtract(read.map { properties[Int($0)].asUnwrappedProperty })
				rootLevels[root] = level
			}
		}
		for (root, var level) in rootLevels {
			level.offeredUnread = level.passedNil.intersection((beneathOwnLabelRows?.columns(inRow: root) ?? []).map { properties[Int($0)].asUnwrappedProperty })
			rootLevels[root] = level
		}
		Self.findOffersBesideLoops(in: &rootLevels, graph: graph, edgeIsFill: edgeIsFill)
		self.rootLevels = rootLevels
	}

	/// What the mock of a root passes `nil` at the root's level.
	struct RootLevel {
		/// For each child of the root, the properties, by position, its tree receives only if available that every receiver in
		/// it is passed `nil` for, so that it waits on no sibling for them.
		fileprivate(set) var passedNilByChild = [Int: Set<Int32>]()
		/// The properties, unwrapped, the root's tree receives only if available that every receiver is passed `nil` for.
		fileprivate(set) var passedNil = Set<Property>()
		/// Those of `passedNil` that a declaration of their label in another form leaves `nil` at some place. `mock()` offers
		/// such a value, as 2.4.6 does, though nothing reads it.
		fileprivate(set) var offeredUnread = Set<Property>()
		/// Those of `offeredUnread` that the mock offers for a loop, or a mock that takes builders, beside them (`TypeFactsReceives.offeredUnreadBesideLoop`).
		fileprivate(set) var offeredUnreadBesideLoop = Set<Property>()
	}

	/// Finds `RootLevel.offeredUnreadBesideLoop` of each level. One pass over the graph for the module, children first; none
	/// where no mock offers a value that nothing reads.
	private static func findOffersBesideLoops(in rootLevels: inout [Int: RootLevel], graph: OrderedGraph<TypeFactsDeclaration>, edgeIsFill: [Bool]) {
		guard rootLevels.values.contains(where: { !$0.offeredUnread.isEmpty }) else { return }
		let nodes = graph.nodes
		var typesOnLoops = Set<TypeDescription>()
		var reachesLoopByComponent = [Bool](repeating: false, count: graph.componentCount)
		var callsMockWithBuildersByComponent = [Bool](repeating: false, count: graph.componentCount)
		var reachesOpenPlaceByComponent = [Bool](repeating: false, count: graph.componentCount)
		for node in nodes.indices.sorted(by: { (graph.componentByNode[$0], $0) < (graph.componentByNode[$1], $1) }) {
			let component = Int(graph.componentByNode[node])
			if graph.isOnCycle(node) {
				typesOnLoops.insert(nodes[node].scope.instantiable.concreteInstantiable)
				reachesLoopByComponent[component] = true
			} else {
				reachesLoopByComponent[component] = graph.edgeIndices(from: node).contains { !edgeIsFill[$0] && reachesLoopByComponent[Int(graph.componentByNode[Int(graph.edgeTargets[$0])])] }
			}
			if nodes[node].callsPublicMockWithBuilders {
				callsMockWithBuildersByComponent[component] = true
			}
			if graph.instantiatesWhatNothingBuilds(at: node) {
				reachesOpenPlaceByComponent[component] = true
			}
			for edge in graph.edgeIndices(from: node) where !edgeIsFill[edge] {
				let target = Int(graph.componentByNode[Int(graph.edgeTargets[edge])])
				if callsMockWithBuildersByComponent[target] {
					callsMockWithBuildersByComponent[component] = true
				}
				if reachesOpenPlaceByComponent[target] {
					reachesOpenPlaceByComponent[component] = true
				}
			}
		}
		GenerationWork.record(nodes.count + 2 * graph.edgeTargets.count, by: .workingOutMockParameters)
		for (root, var level) in rootLevels where !level.offeredUnread.isEmpty {
			let mockReachesLoop = reachesLoopByComponent[Int(graph.componentByNode[root])]
			var labels = Set<String>()
			for edge in graph.edgeIndices(from: root) where !edgeIsFill[edge] {
				let child = nodes[Int(graph.edgeTargets[edge])]
				if let builder = child.property, TypeFactsReceives.offersUnreadBesideLoop(ofLabelOf: builder, isOnLoop: typesOnLoops.contains(child.scope.instantiable.concreteInstantiable), mockReachesLoop: mockReachesLoop) {
					labels.insert(builder.label)
				}
			}
			GenerationWork.record(graph.edgeIndices(from: root).count, by: .workingOutMockParameters)
			let rootComponent = Int(graph.componentByNode[root])
			let takesBuilders = callsMockWithBuildersByComponent[rootComponent] || nodes[root].scope.instantiable.generatesDependencyTree && reachesOpenPlaceByComponent[rootComponent]
			level.offeredUnreadBesideLoop = takesBuilders ? level.offeredUnread : level.offeredUnread.filter { labels.contains($0.label) }
			rootLevels[root] = level
		}
	}

	/// The level of each root that binds a label in several forms, some receive of which may be passed `nil`.
	let rootLevels: [Int: RootLevel]

	/// The labels among `pinnableLabels` that the mock of the root at `root` binds in several forms: a label bound in one form
	/// hands every receive of it that one declaration, so nothing is passed `nil` for it. What binds a label is a receive
	/// that reaches the root or a child it builds, and what the root declares itself.
	private static func labelsBoundInSeveralForms(byRootAt root: Int, among pinnableLabels: Set<String>, graph: OrderedGraph<TypeFactsDeclaration>, receives: TypeFactsReceives, properties: [Property]) -> Set<String> {
		var formsByLabel = [String: Set<Property>]()
		func bind(_ property: Property) {
			if pinnableLabels.contains(property.label) {
				formsByLabel[property.label, default: []].insert(property.asUnwrappedProperty)
			}
		}
		for node in [root] + graph.edges(from: root).map(Int.init) {
			let received = receives.received.columns(inRow: node)
			GenerationWork.record(received.count, by: .workingOutMockParameters)
			for property in received {
				bind(properties[Int(property)])
			}
			if let property = graph.nodes[node].property {
				bind(property)
			}
		}
		for dependency in graph.nodes[root].scope.instantiable.dependencies where !dependency.source.isReceived {
			bind(dependency.property)
		}
		return Set(formsByLabel.lazy.filter { $0.value.count > 1 }.map(\.key))
	}

	/// Numbers `items` so that those of one label follow each other, in the numbers `own` holds too, and returns the numbers of
	/// each label.
	private static func numberByLabel<Item>(_ items: inout [Item], own: inout [[Int32]], label: (Item) -> String) -> [String: Range<Int32>] {
		var numbersByLabel = [String: [Int]]()
		for (number, item) in items.enumerated() {
			numbersByLabel[label(item), default: []].append(number)
		}
		var newNumbers = [Int32](repeating: 0, count: items.count)
		var numbered = [Item]()
		var ranges = [String: Range<Int32>]()
		for (label, numbers) in numbersByLabel.sorted(by: { $0.key < $1.key }) {
			let start = Int32(numbered.count)
			for number in numbers {
				newNumbers[number] = Int32(numbered.count)
				numbered.append(items[number])
			}
			ranges[label] = start..<Int32(numbered.count)
		}
		items = numbered
		own = own.map { $0.map { newNumbers[Int($0)] } }
		return ranges
	}

	/// The forms whose declaration hides a receive only if available of `property` from what is above it.
	private static func formsThatHide(_ property: Property) -> Set<Property> {
		Set([property, property.asUnwrappedProperty] + property.formsReadByOnlyIfAvailableReceive)
	}

	/// A required receive as a pin reads it: its label, and the properties it reads.
	private struct RequiredReceive: Hashable {
		let label: String
		let propertiesRead: Set<Property>
	}

	/// Which receives only if available each required receive pins: those of its label that no one declaration fulfills
	/// beside it. All of a label but a few are pinned, so the few are kept.
	private struct Pins {
		init(required: [RequiredReceive], receives: [Receive], receivesByLabel: [String: Range<Int32>]) {
			// The receives that a declaration of each property fulfills by what it is, and by the instance it provides.
			var receivesByPropertyRead = [Property: [Int32]]()
			var receivesByInstanceRead = [Property: [Int32]]()
			for (index, receive) in receives.enumerated() {
				for property in receive.propertiesRead {
					receivesByPropertyRead[property, default: []].append(Int32(index))
					if let instance = property.asLazilyInstantiatedInstanceProperty {
						receivesByInstanceRead[instance, default: []].append(Int32(index))
					}
				}
			}
			leftByRequired = required.map { requiredReceive in
				requiredReceive.propertiesRead.reduce(into: []) { left, property in
					left.formUnion(receivesByPropertyRead[property] ?? [])
					left.formUnion(receivesByInstanceRead[property] ?? [])
					if let instance = property.asLazilyInstantiatedInstanceProperty {
						left.formUnion(receivesByPropertyRead[instance] ?? [])
					}
				}
			}
			self.receivesByPropertyRead = receivesByPropertyRead
			GenerationWork.record(leftByRequired.reduce(receives.count) { $0 + $1.count }, by: .workingOutMockParameters)
			receivesOfLabelByRequired = required.map { receivesByLabel[$0.label] ?? 0..<0 }
			labelByRequired = required.map(\.label)
			labelByReceive = receives.map(\.property.label)
		}

		/// Whether a required receive pins any receive.
		func pinsAny(_ requiredReceive: Int32) -> Bool {
			let left = leftByRequired[Int(requiredReceive)]
			return receivesOfLabelByRequired[Int(requiredReceive)].contains { !left.contains($0) }
		}

		/// Whether a declaration of `property` hides every form that some receive of `receives`, those of its label, reads.
		func hidesAny(of receives: Range<Int32>, declaring property: Property) -> Bool {
			guard !receives.isEmpty else { return false }
			let read = CycleParameter.forms(providedBy: property).reduce(into: Set<Int32>()) { $0.formUnion(receivesByPropertyRead[$1] ?? []) }
			GenerationWork.record(read.count, by: .workingOutMockParameters)
			return read.count < receives.count
		}

		/// The receives `requiredReceive` pins, as the ranges between those it leaves.
		func receives(pinnedBy requiredReceive: Int32) -> [Range<Int32>] {
			let ofLabel = receivesOfLabelByRequired[Int(requiredReceive)]
			var ranges = [Range<Int32>]()
			var start = ofLabel.lowerBound
			for left in leftByRequired[Int(requiredReceive)].sorted() where ofLabel.contains(left) {
				if start < left {
					ranges.append(start..<left)
				}
				start = left + 1
			}
			if start < ofLabel.upperBound {
				ranges.append(start..<ofLabel.upperBound)
			}
			return ranges
		}

		/// What any of `requiredReceives` pins.
		func pinned(by requiredReceives: [Int32]) -> PinnedReceives {
			PinnedReceives(pins: self, requiredByLabel: Dictionary(grouping: requiredReceives, by: { labelByRequired[Int($0)] }))
		}

		struct PinnedReceives {
			fileprivate let pins: Pins
			fileprivate let requiredByLabel: [String: [Int32]]

			func contains(_ receive: Int32) -> Bool {
				requiredByLabel[pins.labelByReceive[Int(receive)]]?.contains { !pins.leftByRequired[Int($0)].contains(receive) } ?? false
			}
		}

		/// The receives that read each property.
		private let receivesByPropertyRead: [Property: [Int32]]
		/// For each required receive, the receives it doesn't pin.
		private let leftByRequired: [Set<Int32>]
		private let receivesOfLabelByRequired: [Range<Int32>]
		private let labelByRequired: [String]
		private let labelByReceive: [String]
	}

	/// A receive only if available: the property it receives from above, and the properties it reads.
	private struct Receive: Hashable {
		let property: Property
		let propertiesRead: Set<Property>
	}
}
