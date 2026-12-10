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

/// The declarations that two or more seams' trees share, made once per module before the seams settle: declarations
/// with no seam call, fill, hole or cycle at or beneath them, so that each one's tree is the same in every seam's walk.
/// Every child of a shared declaration is shared too.
protocol SeamSharedDeclarations {
	/// The number of shared declarations, whose IDs are `0..<sharedDeclarationCount`.
	var sharedDeclarationCount: Int { get }
	/// The shared declaration of `id`.
	func sharedDeclaration(at id: Int) -> TypeFactsDeclaration
	/// The IDs of the declaration's children, in the order of its edges.
	func sharedChildren(ofDeclarationAt id: Int) -> [Int]
	/// Whether some seam's tree reaches the declaration from a declaration that is not shared: the seam's root, a child
	/// of the root, or a declaration with a seam call, fill, hole or cycle at or beneath it.
	func isReachedFromOutside(_ id: Int) -> Bool
}

extension DependencyTreeGenerator {
	/// A receive's declaration: one type's receive of one property, at one location.
	struct SeamReceiverDeclaration: Hashable, Sendable {
		let declaringType: TypeDescription
		let declarationLocation: Dependency.DeclarationLocation?
		let property: Property
	}

	/// The receivers of the trees of the declarations that seams share (`SeamSharedDeclarations`), made once per module,
	/// which each seam's walk of its receivers takes where it reaches a shared declaration from outside, rather than
	/// walking the declaration's tree again (`FactsReceiversWalk`).
	///
	/// A shared tree holds no seam call, fill or cycle, so what a walk finds in it depends only on what is provided from
	/// above the declaration (the frame's properties, and the memos the nearest fills above bind by label): each receive
	/// in the tree is found at the first place the walk reaches it unprovided by the declarations between, unless a memo
	/// above serves it, in which case at the first such place where a declaration between hides that memo. A row keeps
	/// both places of each receive, in the walk's order, so a seam's walk finds the same receivers, in the same order, as
	/// its walk of the whole tree would.
	struct SeamReceiverRows: Sendable {
		/// A receive of a shared tree that leaves it on some path.
		struct Item: Sendable {
			/// The receiver the walk keeps.
			let receiver: SeamReceiver
			/// The receive's declaration, as a dense ID across the module's rows.
			let declarationID: Int32
			/// The property a provision above the tree must provide to keep it: the received property, or an alias's
			/// fulfilling property.
			let property: Property
			/// The first place, in the walk's order, where no declaration between provides the property.
			let firstUnprovided: Int32
			/// The first such place where a declaration between also declares the property's label, which hides a fill's
			/// memo of it, or -1 where there is none.
			let firstUnprovidedBeneathLabel: Int32
		}

		/// What a seam's signature folds of one shared declaration's tree, as `SeamSignatureFolds` folds a seam's tree:
		/// the receives each fold carries up to the declaration. A fold that compares forms where the seam's world does
		/// (`SeamSignatureFolds.makesFormsCompared(_:ownOnlyIfAvailable:)`) holds a set for either answer: the seam's world
		/// compares them where any of its declarations, this tree's among them, makes it.
		struct ReceiveSets: Sendable {
			/// The properties the tree requires from above it.
			let required: Set<Property>
			/// The properties the tree receives only if available from above it, where the world does not compare forms.
			let onlyIfAvailable: Set<Property>
			/// The properties the tree receives only if available from above it, where the world compares forms.
			let onlyIfAvailableComparingForms: Set<Property>
			/// The properties the tree requires through `onlyIfAvailable` aliases, where the world does not compare forms.
			let requiredAliasFulfilling: Set<Property>
			/// The properties the tree requires through `onlyIfAvailable` aliases, where the world compares forms.
			let requiredAliasFulfillingComparingForms: Set<Property>
			/// Whether a declaration of the tree makes the world compare forms.
			let makesFormsCompared: Bool
		}

		/// The receives of one shared declaration's tree, and what the tree reads from above it.
		struct Row: Sendable {
			/// Each receive that leaves the tree on some path, in the order of `firstUnprovided`.
			let items: [Item]
			/// What the tree receives from above it: each received property and alias's fulfilling property of its
			/// declarations that no declaration above it in the tree provides.
			let requests: [Property]
			/// What the signature's folds carry up to the declaration.
			let receiveSets: ReceiveSets
		}

		/// - Parameter recordFacts: Where each record's facts are read, and made where missing.
		init(shared: some SeamSharedDeclarations, recordFacts: inout TypeFactsRecordFacts.ByRecord) {
			let count = shared.sharedDeclarationCount
			let declarations = (0..<count).map(shared.sharedDeclaration(at:))
			let children = (0..<count).map(shared.sharedChildren(ofDeclarationAt:))
			let provided = declarations.map { declaration -> Set<Property> in
				guard declaration.key.leaf == .none else { return [] }
				return declaration.scope.propertiesToDeclare.union(declaration.scope.instantiable.forwardedReceivableProperties)
			}
			let requests = Self.requests(of: declarations, children: children, provided: provided)
			var rowByKey = [TypeFactsDeclaration.Key: Row]()
			var keysInside = Set<TypeFactsDeclaration.Key>()
			var declarationIDs = [SeamReceiverDeclaration: Int32]()
			let frontiers = (0..<count).filter { shared.isReachedFromOutside($0) && declarations[$0].key.leaf == .none }
			let receiveSets = Self.receiveSets(of: frontiers.map { declarations[$0] }, recordFacts: &recordFacts)
			var frontierIterator = zip(frontiers, receiveSets).makeIterator()
			var nextFrontier = frontierIterator.next()
			for id in 0..<count {
				let key = declarations[id].key
				guard let (frontier, sets) = nextFrontier, frontier == id else {
					keysInside.insert(key)
					continue
				}
				nextFrontier = frontierIterator.next()
				rowByKey[key] = Self.row(
					from: id,
					declarations: declarations,
					children: children,
					provided: provided,
					requests: requests,
					receiveSets: sets,
					declarationIDs: &declarationIDs,
				)
			}
			self.rowByKey = rowByKey
			self.keysInside = keysInside
			self.declarationIDs = declarationIDs
		}

		/// The row of the shared declaration of `key` that some seam's tree reaches from outside, or `nil`.
		func row(of key: TypeFactsDeclaration.Key) -> Row? {
			rowByKey[key]
		}

		/// Whether the declaration of `key` is shared and reached only from shared declarations, so that a walk that
		/// takes rows never reaches it.
		func isInside(_ key: TypeFactsDeclaration.Key) -> Bool {
			keysInside.contains(key)
		}

		/// The dense ID of a declaration some row holds, or `nil`.
		func declarationID(of declaration: SeamReceiverDeclaration) -> Int32? {
			declarationIDs[declaration]
		}

		private let rowByKey: [TypeFactsDeclaration.Key: Row]
		private let keysInside: Set<TypeFactsDeclaration.Key>
		private let declarationIDs: [SeamReceiverDeclaration: Int32]

		/// Whether a declaration of `provided` provides `property`: itself, or the unwrapped form of an optional.
		static func isProvided(_ property: Property, by provided: Set<Property>) -> Bool {
			provided.contains(property) || (property.typeDescription.isOptional && provided.contains(property.asUnwrappedProperty))
		}

		/// What each shared declaration's tree receives from above it, children first. Shared declarations hold no cycle,
		/// so each tree is folded once.
		private static func requests(of declarations: [TypeFactsDeclaration], children: [[Int]], provided: [Set<Property>]) -> [Set<Property>] {
			var requests = [Set<Property>?](repeating: nil, count: declarations.count)
			// Whether each declaration's children were pushed: a declaration is pushed once, so the fold ends.
			var isOpened = [Bool](repeating: false, count: declarations.count)
			for start in declarations.indices where requests[start] == nil {
				var stack = [(id: start, childrenPushed: false)]
				while let (id, childrenPushed) = stack.popLast() {
					guard requests[id] == nil else { continue }
					if childrenPushed {
						var reads = Set(ownRequests(of: declarations[id]))
						for child in children[id] {
							for request in requests[child] ?? [] where !isProvided(request, by: provided[id]) {
								reads.insert(request)
							}
						}
						requests[id] = reads
					} else if !isOpened[id] {
						isOpened[id] = true
						stack.append((id, true))
						for child in children[id] where requests[child] == nil && !isOpened[child] {
							stack.append((child, false))
						}
					}
				}
			}
			return requests.map { $0 ?? [] }
		}

		/// What the signature's folds carry up to each of `frontiers`, folded once over the graph of all their trees: every
		/// declaration's sets are those of its own tree, which every seam that reaches it shares.
		private static func receiveSets(of frontiers: [TypeFactsDeclaration], recordFacts: inout TypeFactsRecordFacts.ByRecord) -> [ReceiveSets] {
			guard !frontiers.isEmpty else { return [] }
			let graph = OrderedGraph(roots: frontiers) { declaration in
				declaration.edges.map(\.target)
			}
			let nodes = graph.nodes
			let (ownRequired, ownOnlyIfAvailable, declared) = SeamSignatureFolds.ownReceives(of: nodes, recordFacts: &recordFacts)
			let required = SeamSignatureFolds.readsFromAbove(of: graph, own: { ownRequired[$0] }, isHidden: { SeamSignatureFolds.isHidden($0, by: declared[$1]) })
			func onlyIfAvailable(comparesForms: Bool) -> [Set<Property>] {
				SeamSignatureFolds.readsFromAbove(of: graph, own: { ownOnlyIfAvailable[$0] }, isHidden: { SeamSignatureFolds.isHiddenFromOnlyIfAvailableReceive($0, by: declared[$1], comparesForms: comparesForms) })
			}
			func requiredAliasFulfilling(comparesForms: Bool) -> [Set<Property>] {
				SeamSignatureFolds.requiredAliasFulfillingRows(of: graph, declared: declared, requiredRows: required, comparesForms: comparesForms, followsEdge: { _ in true })
			}
			let onlyIfAvailableRows = onlyIfAvailable(comparesForms: false)
			let onlyIfAvailableComparingFormsRows = onlyIfAvailable(comparesForms: true)
			let requiredAliasFulfillingRows = requiredAliasFulfilling(comparesForms: false)
			let requiredAliasFulfillingComparingFormsRows = requiredAliasFulfilling(comparesForms: true)
			// A component's number is lower than that of every component that reaches it, so in number order each node's
			// children are folded before it.
			var makesFormsCompared = [Bool](repeating: false, count: nodes.count)
			for node in nodes.indices.sorted(by: { graph.component(of: $0) < graph.component(of: $1) }) {
				makesFormsCompared[node] = SeamSignatureFolds.makesFormsCompared(nodes[node], ownOnlyIfAvailable: ownOnlyIfAvailable[node])
					|| graph.targets(from: node).contains { makesFormsCompared[$0] }
			}
			return frontiers.map { frontier in
				let node = graph.index(of: frontier) ?? 0
				return ReceiveSets(
					required: required[node],
					onlyIfAvailable: onlyIfAvailableRows[node],
					onlyIfAvailableComparingForms: onlyIfAvailableComparingFormsRows[node],
					requiredAliasFulfilling: requiredAliasFulfillingRows[node],
					requiredAliasFulfillingComparingForms: requiredAliasFulfillingComparingFormsRows[node],
					makesFormsCompared: makesFormsCompared[node],
				)
			}
		}

		/// The properties a declaration receives itself: each received property, and each alias's fulfilling property.
		private static func ownRequests(of declaration: TypeFactsDeclaration) -> [Property] {
			guard declaration.key.leaf == .none else { return [] }
			return declaration.scope.instantiable.dependencies.compactMap { dependency in
				switch dependency.source {
				case .received:
					dependency.property
				case let .aliased(fulfillingProperty, _, _):
					fulfillingProperty
				case .instantiated, .forwarded:
					nil
				}
			}
		}

		/// The row of the tree of the declaration `frontier`, walked as a seam's walk of its receivers walks it
		/// (`FactsReceiversWalk`), with nothing provided from above: each path's places, in the walk's order, and two
		/// visits of a declaration skipped where they agree on what is provided of what its tree reads from above and on
		/// which of the labels it reads a declaration between declares.
		private static func row(
			from frontier: Int,
			declarations: [TypeFactsDeclaration],
			children: [[Int]],
			provided: [Set<Property>],
			requests: [Set<Property>],
			receiveSets: ReceiveSets,
			declarationIDs: inout [SeamReceiverDeclaration: Int32],
		) -> Row {
			struct Frame {
				let id: Int
				let provided: Set<Property>
				let declaredLabels: Set<String>
			}
			struct Visit: Hashable {
				let id: Int
				let provided: Set<Property>
				let declaredLabels: Set<String>
			}
			var items = [Item]()
			var itemIndexByDeclaration = [SeamReceiverDeclaration: Int]()
			var visitsMade = Set<Visit>()
			var place: Int32 = 0
			var framesToVisit = [Frame(id: frontier, provided: [], declaredLabels: [])]
			while let frame = framesToVisit.popLast() {
				let declaration = declarations[frame.id]
				guard declaration.key.leaf == .none else { continue }
				let reads = requests[frame.id]
				let forms = reads.union(reads.lazy.filter(\.typeDescription.isOptional).map(\.asUnwrappedProperty))
				let labels = Set(reads.map(\.label))
				guard visitsMade.insert(Visit(id: frame.id, provided: frame.provided.intersection(forms), declaredLabels: frame.declaredLabels.intersection(labels))).inserted else { continue }
				let instantiable = declaration.scope.instantiable
				let ownProvided = provided[frame.id]
				let initializerAccess = DependencyTreeGenerator.parameterAccess(instantiable.effectiveInitializerAccess)
				for dependency in instantiable.dependencies {
					let receiver: SeamReceiver
					let isProvidedBetween: Bool
					switch dependency.source {
					case .received:
						receiver = SeamReceiver(property: dependency.property, instantiable: instantiable, declarationLocation: dependency.declarationLocation, access: initializerAccess)
						isProvidedBetween = isProvided(dependency.property, by: frame.provided)
					case let .aliased(fulfillingProperty, _, _):
						receiver = SeamReceiver(property: fulfillingProperty, instantiable: instantiable, declarationLocation: dependency.declarationLocation, access: initializerAccess, aliasProperty: dependency.property)
						isProvidedBetween = isProvided(fulfillingProperty, by: frame.provided.union(ownProvided))
					case .instantiated, .forwarded:
						continue
					}
					defer { place += 1 }
					guard !isProvidedBetween else { continue }
					let isBeneathLabel = frame.declaredLabels.contains(receiver.property.label)
					let receiverDeclaration = SeamReceiverDeclaration(declaringType: receiver.declaringType, declarationLocation: receiver.declarationLocation, property: receiver.property)
					if let index = itemIndexByDeclaration[receiverDeclaration] {
						if isBeneathLabel, items[index].firstUnprovidedBeneathLabel < 0 {
							items[index] = Item(receiver: items[index].receiver, declarationID: items[index].declarationID, property: items[index].property, firstUnprovided: items[index].firstUnprovided, firstUnprovidedBeneathLabel: place)
						}
					} else {
						let declarationID: Int32
						if let id = declarationIDs[receiverDeclaration] {
							declarationID = id
						} else {
							declarationID = Int32(declarationIDs.count)
							declarationIDs[receiverDeclaration] = declarationID
						}
						itemIndexByDeclaration[receiverDeclaration] = items.endIndex
						items.append(Item(receiver: receiver, declarationID: declarationID, property: receiver.property, firstUnprovided: place, firstUnprovidedBeneathLabel: isBeneathLabel ? place : -1))
					}
				}
				let childProvided = frame.provided.union(ownProvided)
				let childDeclaredLabels = frame.declaredLabels.union(ownProvided.map(\.label))
				for child in children[frame.id].reversed() {
					framesToVisit.append(Frame(id: child, provided: childProvided, declaredLabels: childDeclaredLabels))
				}
			}
			return Row(items: items, requests: requests[frontier].sorted(), receiveSets: receiveSets)
		}
	}
}
