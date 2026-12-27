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
/// or a constant instantiation) and of every entry inside it. Where none of them is on the stack above a subtree, every
/// cycle the walk finds in the subtree closes on an entry inside it, and the walk takes the same steps in it beneath every
/// stack, so what it finds there is decided once per map (`firstErrorInside`, which `DependencyTreeGenerator`'s
/// `promotionRecordFacts` sets for each record some mock root's walk can reach, `isReached(_:)`, and no other, since a
/// cycle's subtree that no mock root builds can take a walk per path through it): the walk skips a subtree in which nothing closes, and reports the first error of one in
/// which something does at the place the whole walk would walk the subtree, so it reports what it reported before, in the
/// order it did. Beside it, the fold keeps what the reach reads of the subtree (`CycleLabelReach`).
///
/// A lazy cycle makes a strongly connected component of records, each of which reaches the others: its records share one
/// subtree, the union of theirs, and are walked wherever they are reached, since the walk of a record on a cycle depends on
/// the entry it enters the cycle by; a record outside every cycle that reaches one keeps a subtree of its own. The records
/// are visited in `ScopeID` order and every order gives the same components.
///
/// Cost: a record's set is its largest child's, shared, not copied (`LabelSet`), with the labels of its other children
/// and of its own dependencies and entries inserted, each in O(log C) for a set of C labels; a component inserts every
/// label of its records. On a chain each record inserts only its own labels, and where subtrees branch each label moves
/// into a larger set, so a tree of S records inserts O(S log S) labels. A record shared by two subtrees is folded once,
/// and where the sets of both grew out of its own, a record that builds both inserts no label of the nodes they share
/// (`LabelMap.entries(notSharedWith:)`): two types over one chain cost each record that builds both what they add to it.
/// Where one of the two sets grew out of another child's, the shared record's labels are inserted into it, so a graph
/// that shares many subtrees, as a ladder of diamonds does, can insert more: a documented limit, since no algorithm
/// answers which labels each record of a graph that shares subtrees reaches in linear time in general. The walk that decides `firstErrorInside` for a record skips
/// each child whose subtree is decided and closes nothing on the record's entries, so on a chain it walks each record
/// once, and it walks a cycle once for each record outside it that builds a record of it.
/// Memory: the sets' nodes, shared between versions, one path of O(log C) nodes for each insert, and the first error of
/// each subtree that holds one, held for as long as the map's `PromotionRecordFacts`.
struct MockRootCycleSubtrees: Sendable {
	/// No record's subtree, which a map's facts hold until its records are folded.
	init() {
		candidateLabels = []
	}

	/// Folds the subtree of each of `records`, the records of `table` in `ScopeID` order, each strongly connected component
	/// of them after the components it reaches, as Tarjan's algorithm finds them, on a stack of its own so that a deep
	/// chain cannot overflow the thread's. The reach of each subtree keeps only `candidateLabels`
	/// (`DependencyTreeGenerator.candidateCycleLabels(of:)`).
	init(folding records: [ScopeRecord], table: ScopeTable, candidateLabels: Set<String>) {
		self.candidateLabels = candidateLabels
		var labelsInserted = 0
		var reachInserted = 0
		var errorReachInserted = 0
		var childrenByRecord = [ObjectIdentifier: [(property: Property, record: ScopeRecord)]]()
		func children(of record: ScopeRecord) -> [(property: Property, record: ScopeRecord)] {
			if let children = childrenByRecord[ObjectIdentifier(record)] {
				return children
			} else {
				var children = [(property: Property, record: ScopeRecord)]()
				for case let .instantiated(declaredChildProperty, childID, _, _) in record.propertiesToGenerate {
					children.append((declaredChildProperty.asValidatedForDependencyCycles, table[childID]))
				}
				childrenByRecord[ObjectIdentifier(record)] = children
				return children
			}
		}
		var indexByRecord = [ObjectIdentifier: Int]()
		var lowLinkByRecord = [ObjectIdentifier: Int]()
		var recordsOnStack = Set<ObjectIdentifier>()
		var stack = [ScopeRecord]()
		func visit(_ record: ScopeRecord, path: inout [(record: ScopeRecord, nextChild: Int)]) {
			indexByRecord[ObjectIdentifier(record)] = indexByRecord.count
			lowLinkByRecord[ObjectIdentifier(record)] = indexByRecord.count - 1
			recordsOnStack.insert(ObjectIdentifier(record))
			stack.append(record)
			path.append((record, 0))
		}
		for record in records where indexByRecord[ObjectIdentifier(record)] == nil {
			var path = [(record: ScopeRecord, nextChild: Int)]()
			visit(record, path: &path)
			while let top = path.last {
				let current = top.record
				let nextChild = top.nextChild
				let identifier = ObjectIdentifier(current)
				let currentChildren = children(of: current)
				if nextChild < currentChildren.count {
					path[path.count - 1].nextChild += 1
					let child = ObjectIdentifier(currentChildren[nextChild].record)
					if let childIndex = indexByRecord[child] {
						if recordsOnStack.contains(child) {
							lowLinkByRecord[identifier] = min(lowLinkByRecord[identifier, default: 0], childIndex)
						}
					} else {
						visit(currentChildren[nextChild].record, path: &path)
					}
				} else {
					path.removeLast()
					let lowLink = lowLinkByRecord[identifier, default: 0]
					if let parent = path.last?.record {
						lowLinkByRecord[ObjectIdentifier(parent)] = min(lowLinkByRecord[ObjectIdentifier(parent), default: 0], lowLink)
					}
					if lowLink == indexByRecord[identifier] {
						var component = [ScopeRecord]()
						while let member = stack.popLast() {
							recordsOnStack.remove(ObjectIdentifier(member))
							component.append(member)
							guard member !== current else { break }
						}
						fold(component.reversed(), children: children, labelsInserted: &labelsInserted, reachInserted: &reachInserted, errorReachInserted: &errorReachInserted)
					}
				}
			}
		}
		GenerationWork.record(labelsInserted, by: .foldingMockRootCycleSubtrees)
		GenerationWork.record(reachInserted, by: .foldingMockRootCycleLabelReach)
		GenerationWork.record(errorReachInserted, by: .foldingMockRootCycleErrorReach)
	}

	/// The folded subtree of `record`, or `nil` where it is no record of the map.
	func subtree(of record: ScopeRecord) -> Subtree? {
		subtrees[ObjectIdentifier(record)]
	}

	/// The records on no cycle, each after the records it builds: the order in which `firstErrorInside` is decided.
	private(set) var recordsOnNoCycleInFoldOrder = [ScopeRecord]()

	/// Sets the records some mock root's cycle validation can reach (`DependencyTreeGenerator.recordsMockRootCycleWalksReach`),
	/// before what the walk finds in their subtrees is decided: only theirs is.
	mutating func setReachedRecords(_ reachedRecords: Set<ObjectIdentifier>) {
		self.reachedRecords = reachedRecords
	}

	/// Whether some mock root's cycle validation can reach `record`, whose subtree's walk is then decided where it is on no
	/// cycle. The validation asks `replay(_:beneath:)` about reached records alone, which a test checks of every walk
	/// (`MockRootCycleValidationComparison.recordsAskedOutsideReach`).
	func isReached(_ record: ScopeRecord) -> Bool {
		reachedRecords.contains(ObjectIdentifier(record))
	}

	/// Sets the reached records whose subtree holds a record at which a mock root's cycle walk can find an error
	/// (`DependencyTreeGenerator.recordsReachingCycleErrorSites`), before what the walk finds in any subtree is decided.
	mutating func setRecordsReachingErrorSites(_ recordsReachingErrorSites: Set<ObjectIdentifier>) {
		self.recordsReachingErrorSites = recordsReachingErrorSites
	}

	/// Whether the walk can find an error in the subtree of `record` beneath some stack: where it cannot, the walk skips the
	/// subtree. A record no mock root's walk reaches was not searched, so the walk walks it.
	func mayHoldCycleError(beneath record: ScopeRecord) -> Bool {
		!isReached(record) || recordsReachingErrorSites.contains(ObjectIdentifier(record))
	}

	/// Sets what the walk of the subtree of `record`, a reached record on no cycle, from `record` beneath no entry finds.
	mutating func setFirstErrorInside(_ error: DependencyTreeGenerator.DependencyTreeGeneratorError?, of record: ScopeRecord) {
		firstErrorsInside[ObjectIdentifier(record)] = FirstErrorInside(error: error)
	}

	/// What the cycle validation does with `record`, built beneath the entries of `propertyStack`, its own first: skips it
	/// where no error can arise in its subtree beneath the stack (`Subtree.errorLabels`, `Subtree.closesInside`), a cycle's
	/// subtree included; otherwise skips it where nothing closes inside its subtree, reports the first error inside it where
	/// something does, and walks it where its subtree is a cycle's, is not decided yet, or holds a label of the stack.
	func replay(_ record: ScopeRecord, beneath propertyStack: [Property]) -> Replay {
		guard let subtree = subtree(of: record) else { return .walk }
		if !subtree.closesInside, !propertyStack.contains(where: { subtree.errorLabels.contains($0.label) }) {
			return .skip
		} else {
			guard let firstErrorInside = firstErrorsInside[ObjectIdentifier(record)],
			      !propertyStack.contains(where: { subtree.labels.contains($0.label) })
			else { return .walk }
			return firstErrorInside.error.map { .report($0) } ?? .skip
		}
	}

	/// What the cycle validation does with a record (`replay(_:beneath:)`).
	enum Replay {
		case walk
		case skip
		case report(DependencyTreeGenerator.DependencyTreeGeneratorError)
	}

	/// A record's subtree as the walks read it.
	struct Subtree: Sendable {
		/// The labels of the subtree's dependencies that might close a cycle and of its entries.
		let labels: LabelSet
		/// What the reach of unpassable cycle labels reads of the subtree.
		let reach: CycleLabelReach
		/// The labels of the subtree's dependencies that might close a cycle on an entry that is no builder: a receive of a
		/// value, or an instantiation of a constant. A cycle error needs one: `invalidCycle` accepts a receive that closes on
		/// an instantiator, and an instantiation cycle with an instantiator on it. An optional instantiator is a builder too
		/// (`TypeDescription.propertyType` reads through optionality), so a receive of an instantiator, in either form, is none.
		let errorLabels: LabelSet
		/// Whether an entry inside the subtree that is no builder has a label the subtree of the record built for it may close
		/// a cycle on (`errorLabels`): where it is `false` and no entry of the stack above the subtree has such a label, no
		/// error can arise in the subtree, whatever path the walk takes through it.
		let closesInside: Bool
	}

	/// What `DependencyTreeGenerator.canHoldUnpassableCycleLabel(inTreeRootedAt:)` reads of a tree: the
	/// labels its scopes declare and the forms in which they receive each label, the property an alias is fulfilled by
	/// standing for the alias, and whether a label it declares is received in two forms or more.
	struct CycleLabelReach: Sendable {
		/// The reach of a tree whose root declares `ownDeclaredLabels` and receives `ownReceivedForms`, and builds the trees
		/// whose reaches are `children`: the largest child's sets, shared, with the other children's and the root's own
		/// inserted, each insert counted in `inserted`. A label wholly in the largest child is judged there, so only a label
		/// an insert touches is judged again. Only the root's labels among `candidateLabels` are kept, as the children kept
		/// only theirs: a label received in one form across the map and its module's declarations is received in one form in
		/// every tree, so it is never unpassable.
		init(ownDeclaredLabels: some Sequence<String>, ownReceivedForms: [Property], children: [CycleLabelReach], keepingLabelsIn candidateLabels: Set<String>, inserted: inout Int) {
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
				for label in child.declaredLabels.elements(notSharedWith: declaredLabels) {
					insert(declaredLabel: label)
				}
				for (_, forms) in child.receivedForms.entries(notSharedWith: receivedForms) {
					for form in forms {
						insert(receivedForm: form)
					}
				}
			}
			for label in ownDeclaredLabels where candidateLabels.contains(label) {
				insert(declaredLabel: label)
			}
			for form in ownReceivedForms where candidateLabels.contains(form.label) {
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

	/// Folds `component`, a strongly connected component of records, after the components it reaches: a record on no
	/// cycle keeps its largest child's sets, with its other children's and its own labels inserted, and the records of a
	/// cycle share one subtree, made the same way of the children outside the cycle and the labels of every record of it.
	private mutating func fold(
		_ component: some Collection<ScopeRecord>,
		children: (ScopeRecord) -> [(property: Property, record: ScopeRecord)],
		labelsInserted: inout Int,
		reachInserted: inout Int,
		errorReachInserted: inout Int,
	) {
		let members = Set(component.map(ObjectIdentifier.init))
		var childSubtrees = [Subtree]()
		var ownLabels = [String]()
		var ownErrorLabels = [String]()
		var ownDeclaredLabels = [String]()
		var ownReceivedForms = [Property]()
		var isOnCycle = component.count > 1
		var childrenSeen = Set<ObjectIdentifier>()
		for record in component {
			for child in children(record) {
				ownLabels.append(child.property.label)
				if members.contains(ObjectIdentifier(child.record)) {
					isOnCycle = true
				} else if childrenSeen.insert(ObjectIdentifier(child.record)).inserted, let childSubtree = subtrees[ObjectIdentifier(child.record)] {
					childSubtrees.append(childSubtree)
				}
			}
			let instantiable = record.instantiable
			for dependency in instantiable.dependencies where !dependency.isForwarded && dependency.canCloseDependencyCycle {
				let property = (dependency.source.fulfillingProperty ?? dependency.property).asValidatedForDependencyCycles
				guard DependencyTreeGenerator.closingReceive(of: dependency, declaredBy: instantiable) != nil || property.propertyType.isConstant else { continue }
				ownLabels.append(property.label)
				if !ScopeGenerator.isBuilder(property) {
					ownErrorLabels.append(property.label)
				}
			}
			ownDeclaredLabels.append(contentsOf: record.declaredLabels.sorted())
			ownReceivedForms.append(contentsOf: CycleLabelReach.receivedForms(of: instantiable))
		}
		// The largest child's set, the first of the largest, is kept, and the others' labels are inserted into it.
		let largestChildIndex = childSubtrees.indices.max { childSubtrees[$0].labels.count < childSubtrees[$1].labels.count || (childSubtrees[$0].labels.count == childSubtrees[$1].labels.count && $0 > $1) }
		var labels = largestChildIndex.map { childSubtrees[$0].labels } ?? LabelSet()
		for (index, childSubtree) in childSubtrees.enumerated() where index != largestChildIndex {
			for label in childSubtree.labels.elements(notSharedWith: labels) {
				labelsInserted += 1
				labels.insert(label)
			}
		}
		for label in ownLabels {
			labelsInserted += 1
			labels.insert(label)
		}
		let reach = CycleLabelReach(
			ownDeclaredLabels: ownDeclaredLabels,
			ownReceivedForms: ownReceivedForms,
			children: childSubtrees.map(\.reach),
			keepingLabelsIn: candidateLabels,
			inserted: &reachInserted,
		)
		// The labels an error can close on, kept as `labels` is: the largest child's set, the others' inserted into it.
		let largestErrorChildIndex = childSubtrees.indices.max { childSubtrees[$0].errorLabels.count < childSubtrees[$1].errorLabels.count || (childSubtrees[$0].errorLabels.count == childSubtrees[$1].errorLabels.count && $0 > $1) }
		var errorLabels = largestErrorChildIndex.map { childSubtrees[$0].errorLabels } ?? LabelSet()
		for (index, childSubtree) in childSubtrees.enumerated() where index != largestErrorChildIndex {
			for label in childSubtree.errorLabels.elements(notSharedWith: errorLabels) {
				errorReachInserted += 1
				errorLabels.insert(label)
			}
		}
		for label in ownErrorLabels {
			errorReachInserted += 1
			errorLabels.insert(label)
		}
		// An entry of the component that is no builder closes inside where the subtree of the record built for it may close
		// a cycle on its label: the component's own set for a record of the component, a folded child's otherwise.
		var closesInside = childSubtrees.contains(where: \.closesInside)
		for record in component where !closesInside {
			for child in children(record) where !ScopeGenerator.isBuilder(child.property) {
				errorReachInserted += 1
				let childErrorLabels = members.contains(ObjectIdentifier(child.record)) ? errorLabels : subtrees[ObjectIdentifier(child.record)]?.errorLabels
				if childErrorLabels?.contains(child.property.label) ?? false {
					closesInside = true
					break
				}
			}
		}
		let subtree = Subtree(labels: labels, reach: reach, errorLabels: errorLabels, closesInside: closesInside)
		for record in component {
			subtrees[ObjectIdentifier(record)] = subtree
		}
		if !isOnCycle {
			recordsOnNoCycleInFoldOrder.append(contentsOf: component)
		}
	}

	/// What the walk of a record's subtree from the record finds: the first error, or none.
	private struct FirstErrorInside: Sendable {
		let error: DependencyTreeGenerator.DependencyTreeGeneratorError?
	}

	private var subtrees = [ObjectIdentifier: Subtree]()

	/// The labels some record of the map or some declaration of its module receives in two forms or more, the only labels
	/// whose forms the reaches keep (`DependencyTreeGenerator.candidateCycleLabels(of:)`). A mock root's own receives are a
	/// declaration's (`mockRootInstantiable(for:scope:)` keeps a subset of its dependencies), so the reach of its tree keeps
	/// these too. Memory: one string per label received in two forms, for as long as the map's facts.
	let candidateLabels: Set<String>
	private var firstErrorsInside = [ObjectIdentifier: FirstErrorInside]()
	/// The records some mock root's cycle validation can reach. Memory: one identifier per reached record, for as long as
	/// the map's facts.
	private var reachedRecords = Set<ObjectIdentifier>()
	/// The reached records whose subtree holds a record at which the walk can find an error. Memory: one identifier per
	/// such record, for as long as the map's facts.
	private var recordsReachingErrorSites = Set<ObjectIdentifier>()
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

	/// The labels of the set but for those in nodes it shares with `other`, which holds them too, in the trie's order, which
	/// is the same on every run.
	func elements(notSharedWith other: LabelSet) -> [String] {
		labels.entries(notSharedWith: other.labels).map(\.label)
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
		while case let .branch(branch) = node {
			node = (hash >> depth) & 1 == 0 ? branch.zero : branch.one
			depth += 1
		}
		guard case let .leaf(leaf) = node, leaf.hash == hash else { return nil }
		return leaf.entries.first { $0.label == label }?.value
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

	/// The labels of the map with their values but for those in nodes it shares with `other`, which holds the same values of
	/// them, in the trie's order, which is the same on every run. The work grows with the nodes that aren't shared.
	func entries(notSharedWith other: LabelMap) -> [(label: String, value: Value)] {
		var entries = [(label: String, value: Value)]()
		var nodes = [(node: root, other: other.root)]
		while let (node, other) = nodes.popLast() {
			switch node {
			case .empty:
				break
			case let .leaf(leaf):
				if case let .leaf(otherLeaf) = other, leaf === otherLeaf {
					continue
				}
				entries += leaf.entries
			case let .branch(branch):
				if case let .branch(otherBranch) = other {
					if branch !== otherBranch {
						nodes.append((branch.one, otherBranch.one))
						nodes.append((branch.zero, otherBranch.zero))
					}
				} else {
					nodes.append((branch.one, .empty))
					nodes.append((branch.zero, .empty))
				}
			}
		}
		return entries
	}

	private var root = Node.empty

	private enum Node: Sendable {
		case empty
		case leaf(Leaf)
		case branch(Branch)
	}

	/// Every label of one hash, with its value. An object, so that two maps that share it can tell.
	private final class Leaf: Sendable {
		init(hash: UInt64, entries: [(label: String, value: Value)]) {
			self.hash = hash
			self.entries = entries
		}

		let hash: UInt64
		let entries: [(label: String, value: Value)]
	}

	/// The labels whose hash has the bit of the node's depth clear, and those whose hash has it set. An object, as `Leaf` is.
	private final class Branch: Sendable {
		init(zero: Node, one: Node) {
			self.zero = zero
			self.one = one
		}

		let zero: Node
		let one: Node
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
		case let .leaf(leaf):
			guard leaf.hash != hash else {
				return updating(label, hash: hash, inLeafOf: leaf.entries, update)
			}
			// Two hashes differ in some bit at or below this depth, so the split ends.
			return update(nil).map { (splitting(node, leafHash: leaf.hash, from: .leaf(Leaf(hash: hash, entries: [(label, $0)])), hash: hash, depth: depth), true) }
		case let .branch(branch):
			if (hash >> depth) & 1 == 0 {
				return updating(label, hash: hash, in: branch.zero, depth: depth + 1, update).map { (.branch(Branch(zero: $0.0, one: branch.one)), $0.added) }
			} else {
				return updating(label, hash: hash, in: branch.one, depth: depth + 1, update).map { (.branch(Branch(zero: branch.zero, one: $0.0)), $0.added) }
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
			return (.leaf(Leaf(hash: hash, entries: entries)), false)
		} else {
			return update(nil).map { (.leaf(Leaf(hash: hash, entries: entries + [(label, $0)])), true) }
		}
	}

	/// A branch holding the leaves `existing` and `new`, of different hashes, beneath the depth where their bits differ.
	private static func splitting(_ existing: Node, leafHash: UInt64, from new: Node, hash: UInt64, depth: UInt64) -> Node {
		let existingBit = (leafHash >> depth) & 1
		guard existingBit == (hash >> depth) & 1 else {
			return .branch(existingBit == 0 ? Branch(zero: existing, one: new) : Branch(zero: new, one: existing))
		}
		let deeper = splitting(existing, leafHash: leafHash, from: new, hash: hash, depth: depth + 1)
		return .branch(existingBit == 0 ? Branch(zero: deeper, one: .empty) : Branch(zero: .empty, one: deeper))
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
	/// How many times the walk that skips subtrees asked about a record no mock root's walk can reach
	/// (`MockRootCycleSubtrees.isReached(_:)`), whose subtree's walk the module never decided, where this compares the
	/// cycle validation: always zero, since the reach holds every record a walk can meet.
	public let recordsAskedOutsideReach: Int?
}
