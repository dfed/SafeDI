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
/// folds nothing. The two folds follow each edge once, and a root reads the rows of itself and of its children. What a
/// required receive pins is kept as what it leaves (`Pins`), so judging it grows with the forms one label is received in,
/// never with their square.
struct MockParameterPins {
	/// - Parameters:
	///   - receives: What each declaration's tree receives from above it, by the positions of `properties`.
	///   - declaredProperties: What a declaration's type declares for its tree.
	init(graph: OrderedGraph<TypeFactsDeclaration>, roots: [Int], edgeIsFill: [Bool], receives receivesFromAbove: TypeFactsReceives, properties: [Property], declaredProperties: (TypeFactsDeclaration) -> [Property]) {
		let nodes = graph.nodes
		let reads = nodes.map { node in
			node.key.leaf == .none ? DependencyTreeGenerator.mockRootPinReads(of: node.scope) : (required: [], onlyIfAvailable: [], neverPinned: [], declaredProperties: [], declaredLabels: [])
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
			(read.onlyIfAvailable.map { ($0, true) } + read.neverPinned.map { ($0, false) }).map { receive, isPinnable -> Int32 in
				let ownReceive = Receive(property: receive.property, propertiesRead: DependencyTreeGenerator.propertiesRead(byReceiveOf: receive.dependency), isPinnable: isPinnable)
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
		for root in roots where promotedChildren[root] == nil {
			let instantiated = Set(nodes[root].scope.instantiable.dependencies.compactMap { $0.source.isInstantiated ? $0.property : nil })
			var promoted = [Int]()
			for edge in graph.edgeIndices(from: root) where !edgeIsFill[edge] {
				let target = Int(graph.edgeTargets[edge])
				if let property = nodes[target].property, nodes[target].key.leaf == .none, !instantiated.contains(property) {
					promoted.append(target)
				}
			}
			promotedChildren[root] = promoted
		}

		let mockedRoots = Set(roots.filter { nodes[$0].scope.instantiable.isRoot })
		guard !pinnableLabels.isEmpty || !mockedRoots.isEmpty else {
			rootLevels = [:]
			return
		}
		// What a tree reads from above it stops at the nearest declaration of the label, in whichever form. What fills a place of
		// another module's library type stops at what the place hands it alone.
		func rowsFromAbove(_ own: [[Int32]], labels: [String: Range<Int32>], columnCount: Int) -> BitRows {
			ReadsFromAbove(
				graph: graph,
				own: BitRows(rowCount: nodes.count, columnCount: columnCount) { node, insert in own[node].forEach(insert) },
				hidden: BitRows(rowCount: nodes.count, columnCount: columnCount) { _, _ in },
				hiddenAtEdge: BitRows.ofRanges(rowCount: graph.edgeTargets.count, columnCount: columnCount) { edge, insert in
					let hiddenLabels = edgeIsFill[edge]
						? Set(receivesFromAbove.hiddenFromCaller(atEdge: edge).map { properties[Int($0)].label })
						: reads[sourceByEdge[edge]].declaredLabels
					for label in hiddenLabels where pinnableLabels.contains(label) {
						labels[label].map(insert)
					}
				},
			).rowsCountedForMockParameters
		}
		var sourceByEdge = [Int](repeating: 0, count: graph.edgeTargets.count)
		for node in nodes.indices {
			for edge in graph.edgeIndices(from: node) {
				sourceByEdge[edge] = node
			}
		}
		let requiredRows = rowsFromAbove(ownRequired, labels: requiredByLabel, columnCount: required.count)
		let receivedRows = rowsFromAbove(ownReceives, labels: receivesByLabel, columnCount: receives.count)

		var rootLevels = [Int: RootLevel]()
		for root in roots where rootLevels[root] == nil {
			let isAppRoot = mockedRoots.contains(root)
			/// What `node` receives only if available, of the labels that a mock may pass `nil` for.
			func received(by node: Int) -> [Int32] {
				let received = receivesFromAbove.receivedIncludingFills(inRow: node)
				GenerationWork.record(received.count, by: .workingOutMockParameters)
				return received.filter { (isAppRoot || pinnableLabels.contains(properties[Int($0)].label)) && !receivesFromAbove.requiredIncludingFills.contains($0, inRow: node) }
			}
			let receivedByRoot = received(by: root)
			let promotedChildren = promotedChildren[root] ?? []
			let children = graph.edgeIndices(from: root).map { (node: Int(graph.edgeTargets[$0]), isFill: edgeIsFill[$0]) }
			guard !receivedByRoot.isEmpty || children.contains(where: { !received(by: $0.node).isEmpty }) else { continue }
			// Every type of the mocked type's own tree, and the mocked type, reads the one declaration above the tree.
			let pinnedInOwnTree = pins.pinned(by: ownRequired[root] + children.lazy.filter { !promotedChildren.contains($0.node) }.flatMap { requiredRows.columns(inRow: $0.node) })
			let declaredByRoot = Set(declaredProperties(nodes[root]))
			func unpinned(_ received: [Int32], pinned: Pins.PinnedReceives) -> Set<Property> {
				isAppRoot ? [] : Set(received.lazy.filter { !pinned.contains($0) }.map { receives[Int($0)].property })
			}
			let readByRoot = unpinned(ownReceives[root], pinned: pinnedInOwnTree)
			var level = RootLevel()
			var read = readByRoot
			for (child, isFill) in children {
				let receivedByChild = received(by: child)
				guard !receivedByChild.isEmpty else { continue }
				let isPromoted = promotedChildren.contains(child)
				let readByChild = if nodes[child].key.leaf == .alias {
					readByRoot
				} else if isPromoted {
					unpinned(receivedRows.columns(inRow: child), pinned: pins.pinned(by: requiredRows.columns(inRow: child)))
				} else {
					unpinned(receivedRows.columns(inRow: child), pinned: pinnedInOwnTree)
				}
				for column in receivedByChild {
					let property = properties[Int(column)]
					let isDeclaredByRoot = !isPromoted && !isFill && nodes[child].key.leaf == .none && reads[root].declaredLabels.contains(property.label)
					if isDeclaredByRoot {
						if Self.formsThatHide(property).isDisjoint(with: declaredByRoot) {
							level.passedNilByChild[child, default: []].insert(column)
						}
					} else if readByChild.contains(property) {
						if Self.formsThatHide(property).isDisjoint(with: declaredByRoot) {
							read.insert(property)
						}
					} else {
						level.passedNilByChild[child, default: []].insert(column)
					}
				}
			}
			let propertiesReceivedByRoot = receivedByRoot.map { properties[Int($0)] }
			level.passedNil = Set(propertiesReceivedByRoot.lazy.filter { !read.contains($0) }.map(\.asUnwrappedProperty))
				.subtracting(propertiesReceivedByRoot.lazy.filter { read.contains($0) }.map(\.asUnwrappedProperty))
			rootLevels[root] = level
		}
		self.rootLevels = rootLevels
	}

	/// What the mock of a root passes `nil` at the root's level.
	struct RootLevel {
		/// For each child of the root, the properties, by position, its tree receives only if available that every receiver in
		/// it is passed `nil` for, so that it waits on no sibling for them.
		fileprivate(set) var passedNilByChild = [Int: Set<Int32>]()
		/// The properties, unwrapped, the root's tree receives only if available that every receiver is passed `nil` for.
		fileprivate(set) var passedNil = Set<Property>()
	}

	/// The level of each root some receive of which may be passed `nil`.
	let rootLevels: [Int: RootLevel]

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
			isPinnable = receives.map(\.isPinnable)
		}

		/// Whether a required receive pins any receive.
		func pinsAny(_ requiredReceive: Int32) -> Bool {
			let left = leftByRequired[Int(requiredReceive)]
			return receivesOfLabelByRequired[Int(requiredReceive)].contains { isPinnable[Int($0)] && !left.contains($0) }
		}

		/// Whether a declaration of `property` hides every form that some receive of `receives`, those of its label, reads.
		func hidesAny(of receives: Range<Int32>, declaring property: Property) -> Bool {
			guard !receives.isEmpty else { return false }
			let read = CycleParameter.forms(providedBy: property).reduce(into: Set<Int32>()) { $0.formUnion(receivesByPropertyRead[$1] ?? []) }
			GenerationWork.record(read.count, by: .workingOutMockParameters)
			return read.count < receives.count
		}

		/// What any of `requiredReceives` pins.
		func pinned(by requiredReceives: [Int32]) -> PinnedReceives {
			PinnedReceives(pins: self, requiredByLabel: Dictionary(grouping: requiredReceives, by: { labelByRequired[Int($0)] }))
		}

		struct PinnedReceives {
			fileprivate let pins: Pins
			fileprivate let requiredByLabel: [String: [Int32]]

			func contains(_ receive: Int32) -> Bool {
				pins.isPinnable[Int(receive)] && requiredByLabel[pins.labelByReceive[Int(receive)], default: []].contains { !pins.leftByRequired[Int($0)].contains(receive) }
			}
		}

		/// The receives that read each property.
		private let receivesByPropertyRead: [Property: [Int32]]
		/// For each required receive, the receives it doesn't pin.
		private let leftByRequired: [Set<Int32>]
		private let receivesOfLabelByRequired: [Range<Int32>]
		private let labelByRequired: [String]
		private let labelByReceive: [String]
		private let isPinnable: [Bool]
	}

	/// A receive only if available: the property it receives from above, and the properties it reads.
	private struct Receive: Hashable {
		let property: Property
		let propertiesRead: Set<Property>
		/// Whether a required receive of the label may pin it: nothing pins what a called public mock builds itself where it is
		/// handed `nil`.
		let isPinnable: Bool
	}
}
