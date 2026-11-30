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

/// What a mock root's cycle validation (`DependencyTreeGenerator.validateMockRootForCycles`) and its reach of unpassable
/// cycle labels (`DependencyTreeGenerator.canHoldUnpassableCycleLabel(inMockTreeOf:rows:)`) read of a record's subtree to
/// leave it unwalked, folded bottom-up once per frozen mock scope map, beside `PromotionRecordFacts`, and shared by every
/// mock root of the map, whose trees build one record for each shared type.
///
/// A dependency closes a cycle only on an entry of the stack of properties it is built beneath, an entry of its label: so
/// the fold keeps the labels of the subtree's dependencies that might close one (`DependencyTreeGenerator.closingReceive`,
/// or a constant instantiation), and whether an entry inside the subtree carries one of the labels of the dependencies
/// beneath it. A subtree of neither kind, none of whose labels is on the stack above it, closes no cycle, and the walk skips
/// it, reporting what it reported before, in the order it did. A label an entry inside the subtree carries stays in the
/// subtree's set: that entry already keeps the subtree walked, so the set need not drop it, and so a subtree's set holds
/// each of its children's. Beside it, the fold keeps what the reach reads of the subtree (`CycleLabelReach`).
///
/// A record whose subtree reaches a record it is built inside, which only a lazy cycle does, is folded as reaching a
/// cycle, and always walked: its subtree is not a tree. Whether a record reaches one does not depend on where the fold
/// enters the cycle, so the records are folded in `ScopeID` order and every order gives the same subtrees.
///
/// Cost: a record's set is its largest child's, shared, not copied (`LabelSet`), with the labels of its other children
/// and of its own dependencies inserted, each in O(log C) for a set of C labels. On a chain each record inserts only its
/// own labels, and where subtrees branch each label moves into a larger set, so a tree of S records inserts O(S log S)
/// labels. A record shared by two subtrees is folded once, and its labels are inserted into each larger set that holds it,
/// so a graph that shares many subtrees, as a ladder of diamonds does, can insert more: a documented limit, since no
/// algorithm answers which labels each record of a graph that shares subtrees reaches in linear time in general.
/// Memory: the sets' nodes, shared between versions, one path of O(log C) nodes for each insert, held for as long as the
/// map's `PromotionRecordFacts`.
struct MockRootCycleSubtrees: Sendable {
	/// No record's subtree, which a map's facts hold until its records are folded.
	init() {}

	/// Folds the subtree of each of `records`, the records of `table` in `ScopeID` order.
	init(folding records: [ScopeRecord], table: ScopeTable) {
		var labelsInserted = 0
		var reachInserted = 0
		for record in records {
			fold(record, table: table, labelsInserted: &labelsInserted, reachInserted: &reachInserted)
		}
		GenerationWork.record(labelsInserted, by: .foldingMockRootCycleSubtrees)
		GenerationWork.record(reachInserted, by: .foldingMockRootCycleLabelReach)
	}

	/// The folded subtree of `record`, or `nil` where it reaches a record it is built inside, or is no record of the map.
	func subtree(of record: ScopeRecord) -> Subtree? {
		subtrees[ObjectIdentifier(record)]?.subtree
	}

	/// Whether the cycle validation can skip `record`, built beneath the entries of `propertyStack`, its own first: its
	/// subtree is a tree, no entry inside it carries a label of a dependency beneath that entry, and no label of its
	/// dependencies is on the stack.
	func canSkip(_ record: ScopeRecord, beneath propertyStack: [Property]) -> Bool {
		guard let subtree = subtree(of: record), !subtree.closesInside else { return false }
		return !propertyStack.contains { subtree.labels.contains($0.label) }
	}

	/// A record's subtree as the walks read it.
	struct Subtree: Sendable {
		/// The labels of the subtree's dependencies that might close a cycle.
		let labels: LabelSet
		/// Whether an entry inside the subtree carries a label of a dependency beneath it.
		let closesInside: Bool
		/// What the reach of unpassable cycle labels reads of the subtree.
		let reach: CycleLabelReach
	}

	/// What `DependencyTreeGenerator.canHoldUnpassableCycleLabel(inTreeRootedAt:)` reads of a tree: the
	/// labels its scopes declare and the forms in which they receive each label, the property an alias is fulfilled by
	/// standing for the alias, and whether a label it declares is received in two forms or more.
	struct CycleLabelReach: Sendable {
		/// The reach of a tree whose root declares `ownDeclaredLabels` and receives `ownReceivedForms`, and builds the trees
		/// whose reaches are `children`: the largest child's sets, shared, with the other children's and the root's own
		/// inserted, each insert counted in `inserted`. A label wholly in the largest child is judged there, so only a label
		/// an insert touches is judged again.
		init(ownDeclaredLabels: some Sequence<String>, ownReceivedForms: [Property], children: [CycleLabelReach], inserted: inout Int) {
			let largestChildIndex = children.indices.max {
				let lhsSize = children[$0].declaredLabels.count + children[$0].receivedForms.count
				let rhsSize = children[$1].declaredLabels.count + children[$1].receivedForms.count
				return lhsSize < rhsSize || (lhsSize == rhsSize && $0 > $1)
			}
			var declaredLabels = largestChildIndex.map { children[$0].declaredLabels } ?? LabelSet()
			var receivedForms = largestChildIndex.map { children[$0].receivedForms } ?? LabelMap()
			var holdsUnpassableCycleLabel = children.contains(where: \.holdsUnpassableCycleLabel)
			var touchedLabels = [String]()
			func insert(declaredLabel label: String) {
				inserted += 1
				declaredLabels.insert(label)
				touchedLabels.append(label)
			}
			func insert(receivedForm form: Property) {
				inserted += 1
				receivedForms.update(form.label) { forms in
					let forms = forms ?? []
					return forms.contains(form) ? nil : forms + [form]
				}
				touchedLabels.append(form.label)
			}
			for (index, child) in children.enumerated() where index != largestChildIndex {
				for label in child.declaredLabels.elements {
					insert(declaredLabel: label)
				}
				for (_, forms) in child.receivedForms.entries {
					for form in forms {
						insert(receivedForm: form)
					}
				}
			}
			for label in ownDeclaredLabels {
				insert(declaredLabel: label)
			}
			for form in ownReceivedForms {
				insert(receivedForm: form)
			}
			if !holdsUnpassableCycleLabel {
				holdsUnpassableCycleLabel = touchedLabels.contains { declaredLabels.contains($0) && (receivedForms.value(of: $0)?.count ?? 0) > 1 }
			}
			self.declaredLabels = declaredLabels
			self.receivedForms = receivedForms
			self.holdsUnpassableCycleLabel = holdsUnpassableCycleLabel
		}

		/// The forms in which `instantiable`'s dependencies receive a label, as the reach counts them: a receive its property,
		/// and an alias the property it is fulfilled by.
		static func receivedForms(of instantiable: Instantiable) -> [Property] {
			var forms = [Property]()
			for dependency in instantiable.dependencies {
				switch dependency.source {
				case .received:
					forms.append(dependency.property)
				case let .aliased(fulfillingProperty, _, _):
					forms.append(fulfillingProperty)
				case .instantiated,
				     .forwarded:
					break
				}
			}
			return forms
		}

		/// Whether a label the tree declares is received in it in two forms or more.
		let holdsUnpassableCycleLabel: Bool
		private let declaredLabels: LabelSet
		private let receivedForms: LabelMap<[Property]>
	}

	/// Folds `record` and every record its subtree reaches that is not folded yet, each after its children, without
	/// recursion, so that a deep chain cannot overflow the stack.
	private mutating func fold(_ record: ScopeRecord, table: ScopeTable, labelsInserted: inout Int, reachInserted: inout Int) {
		var recordsToFold: [(record: ScopeRecord, childrenFolded: Bool)] = [(record, false)]
		var recordsBeingFolded = Set<ObjectIdentifier>()
		while let (recordToFold, childrenFolded) = recordsToFold.popLast() {
			let identifier = ObjectIdentifier(recordToFold)
			var children = [(property: Property, record: ScopeRecord)]()
			for case let .instantiated(declaredChildProperty, childID, _, _) in recordToFold.propertiesToGenerate {
				children.append((declaredChildProperty.asValidatedForDependencyCycles, table[childID]))
			}
			guard childrenFolded else {
				guard subtrees[identifier] == nil else { continue }
				guard recordsBeingFolded.insert(identifier).inserted else {
					// The record is built inside itself: every record it is built inside reaches a cycle.
					subtrees[identifier] = Folded(subtree: nil)
					continue
				}
				recordsToFold.append((recordToFold, true))
				for child in children.reversed() where subtrees[ObjectIdentifier(child.record)] == nil {
					recordsToFold.append((child.record, false))
				}
				continue
			}
			recordsBeingFolded.remove(identifier)
			guard subtrees[identifier] == nil else { continue }
			var childSubtrees = [Subtree]()
			var closesInside = false
			var reachesCycle = false
			for child in children {
				guard let childSubtree = subtrees[ObjectIdentifier(child.record)]?.subtree else {
					reachesCycle = true
					continue
				}
				// A label of a dependency beneath the child that its own entry carries closes inside this subtree.
				closesInside = closesInside || childSubtree.closesInside || childSubtree.labels.contains(child.property.label)
				childSubtrees.append(childSubtree)
			}
			guard !reachesCycle else {
				subtrees[identifier] = Folded(subtree: nil)
				continue
			}
			// The largest child's set, the first of the largest, is kept, and the others' labels are inserted into it.
			let largestChildIndex = childSubtrees.indices.max { childSubtrees[$0].labels.count < childSubtrees[$1].labels.count || (childSubtrees[$0].labels.count == childSubtrees[$1].labels.count && $0 > $1) }
			var labels = largestChildIndex.map { childSubtrees[$0].labels } ?? LabelSet()
			for (index, childSubtree) in childSubtrees.enumerated() where index != largestChildIndex {
				for label in childSubtree.labels.elements {
					labelsInserted += 1
					labels.insert(label)
				}
			}
			let instantiable = recordToFold.instantiable
			for dependency in instantiable.dependencies where !dependency.isForwarded && dependency.canCloseDependencyCycle {
				let property = (dependency.source.fulfillingProperty ?? dependency.property).asValidatedForDependencyCycles
				guard DependencyTreeGenerator.closingReceive(of: dependency, declaredBy: instantiable) != nil || property.propertyType.isConstant else { continue }
				labelsInserted += 1
				labels.insert(property.label)
			}
			let reach = CycleLabelReach(
				ownDeclaredLabels: recordToFold.declaredLabels.sorted(),
				ownReceivedForms: CycleLabelReach.receivedForms(of: instantiable),
				children: childSubtrees.map(\.reach),
				inserted: &reachInserted,
			)
			subtrees[identifier] = Folded(subtree: Subtree(labels: labels, closesInside: closesInside, reach: reach))
		}
	}

	/// A folded record: its subtree, or `nil` where it reaches a record it is built inside.
	private struct Folded: Sendable {
		let subtree: Subtree?
	}

	private var subtrees = [ObjectIdentifier: Folded]()
}

/// A persistent set of labels (`LabelMap`): an insert shares the nodes of the set it was made from rather than copying
/// them, so that a record's set can grow out of its child's while the child keeps its own.
struct LabelSet: Sendable {
	/// The number of labels in the set.
	var count: Int {
		labels.count
	}

	func contains(_ label: String) -> Bool {
		labels.value(of: label) != nil
	}

	mutating func insert(_ label: String) {
		labels.update(label) { $0 == nil ? () : nil }
	}

	/// The labels of the set, in the trie's order, which is the same on every run.
	var elements: [String] {
		labels.entries.map(\.label)
	}

	private var labels = LabelMap<Void>()
}

/// A persistent map from labels to values: a binary trie on a hash of each label that is the same on every run, whose
/// nodes an update shares with the map it was made from rather than copying them.
struct LabelMap<Value: Sendable>: Sendable {
	/// The number of labels the map holds a value of.
	private(set) var count = 0

	func value(of label: String) -> Value? {
		let hash = Self.hash(of: label)
		var node = root
		var depth: UInt64 = 0
		while case let .branch(zero, one) = node {
			node = (hash >> depth) & 1 == 0 ? zero : one
			depth += 1
		}
		guard case let .leaf(leafHash, entries) = node, leafHash == hash else { return nil }
		return entries.first { $0.label == label }?.value
	}

	/// Sets the value of `label` to what `update` returns from its value, or `nil` where it has none, and leaves the map as
	/// it is where `update` returns `nil`.
	mutating func update(_ label: String, _ update: (Value?) -> Value?) {
		let hash = Self.hash(of: label)
		guard let (newRoot, added) = Self.updating(label, hash: hash, in: root, depth: 0, update) else { return }
		root = newRoot
		if added {
			count += 1
		}
	}

	/// The labels of the map with their values, in the trie's order, which is the same on every run.
	var entries: [(label: String, value: Value)] {
		var entries = [(label: String, value: Value)]()
		var nodes = [root]
		while let node = nodes.popLast() {
			switch node {
			case .empty:
				break
			case let .leaf(_, leafEntries):
				entries += leafEntries
			case let .branch(zero, one):
				nodes.append(one)
				nodes.append(zero)
			}
		}
		return entries
	}

	private var root = Node.empty

	indirect private enum Node: Sendable {
		case empty
		/// Every label of one hash, with its value.
		case leaf(hash: UInt64, entries: [(label: String, value: Value)])
		/// The labels whose hash has the bit of this depth clear, and those whose hash has it set.
		case branch(zero: Node, one: Node)
	}

	/// The FNV-1a hash of the label's UTF-8 bytes: unlike `Hasher`, the same in every process.
	private static func hash(of label: String) -> UInt64 {
		var hash: UInt64 = 0xCBF29CE484222325
		for byte in label.utf8 {
			hash = (hash ^ UInt64(byte)) &* 0x100000001B3
		}
		return hash
	}

	/// The node made of `node` with the value of `label` updated, and whether `label` was added, or `nil` where `update`
	/// changes nothing. Its depth is at most a hash's 64 bits.
	private static func updating(_ label: String, hash: UInt64, in node: Node, depth: UInt64, _ update: (Value?) -> Value?) -> (Node, added: Bool)? {
		switch node {
		case .empty:
			return updating(label, hash: hash, inLeafOf: [], update)
		case let .leaf(leafHash, entries):
			guard leafHash != hash else {
				return updating(label, hash: hash, inLeafOf: entries, update)
			}
			// Two hashes differ in some bit at or below this depth, so the split ends.
			return update(nil).map { (splitting(node, leafHash: leafHash, from: .leaf(hash: hash, entries: [(label, $0)]), hash: hash, depth: depth), true) }
		case let .branch(zero, one):
			if (hash >> depth) & 1 == 0 {
				return updating(label, hash: hash, in: zero, depth: depth + 1, update).map { (.branch(zero: $0.0, one: one), $0.added) }
			} else {
				return updating(label, hash: hash, in: one, depth: depth + 1, update).map { (.branch(zero: zero, one: $0.0), $0.added) }
			}
		}
	}

	/// The leaf of `hash` made of `entries`, every label of that hash, with the value of `label` updated, and whether
	/// `label` was added, or `nil` where `update` changes nothing.
	private static func updating(_ label: String, hash: UInt64, inLeafOf entries: [(label: String, value: Value)], _ update: (Value?) -> Value?) -> (Node, added: Bool)? {
		if let index = entries.firstIndex(where: { $0.label == label }) {
			guard let value = update(entries[index].value) else { return nil }
			var entries = entries
			entries[index].value = value
			return (.leaf(hash: hash, entries: entries), false)
		} else {
			return update(nil).map { (.leaf(hash: hash, entries: entries + [(label, $0)]), true) }
		}
	}

	/// A branch holding the leaves `existing` and `new`, of different hashes, beneath the depth where their bits differ.
	private static func splitting(_ existing: Node, leafHash: UInt64, from new: Node, hash: UInt64, depth: UInt64) -> Node {
		let existingBit = (leafHash >> depth) & 1
		guard existingBit == (hash >> depth) & 1 else {
			return existingBit == 0 ? .branch(zero: existing, one: new) : .branch(zero: new, one: existing)
		}
		let deeper = splitting(existing, leafHash: leafHash, from: new, hash: hash, depth: depth + 1)
		return existingBit == 0 ? .branch(zero: deeper, one: .empty) : .branch(zero: .empty, one: deeper)
	}
}

/// A mock root's cycle validation as it walks its records and skips subtrees (`MockRootCycleSubtrees`) and as the whole
/// walk of its scope makes it, and the reach of unpassable cycle labels as the folded subtrees and the walk of its scope
/// answer it, handed to `comparesWholeWalk`, which the tests set, never the tool: the two agree on every test graph. The
/// walks of the scope run only where it is set.
public enum MockRootCycleValidationObservation {
	@TaskLocal public static var comparesWholeWalk: TaskLocalFunction<@Sendable (MockRootCycleValidationComparison) -> Void>?
}

/// One mock root's cycle validation, as the walk that skips subtrees and the whole walk report it, or its reach of
/// unpassable cycle labels, as the folded subtrees and the walk answer it.
public struct MockRootCycleValidationComparison: Sendable {
	/// The mocked type.
	public let root: String
	/// The error the walk that skips subtrees reports, if any.
	public let skippingWalkError: String?
	/// The error the whole walk reports, if any.
	public let wholeWalkError: String?
	/// Whether the folded subtrees say the tree can hold an unpassable cycle label, where this compares the reach.
	public let foldedCycleLabelReach: Bool?
	/// Whether the walk of the scope says the tree can hold one, where this compares the reach.
	public let walkedCycleLabelReach: Bool?
}
