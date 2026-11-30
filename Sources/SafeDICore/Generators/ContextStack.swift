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
/// The declarations being built above a place, each with the IDs a cycle's lookup compares: the property as cycle
/// validation sees it (a lazily instantiated property as the constant it stands for) and the concrete type it is built
/// for, each by its class, which is `==`. A lazily instantiated declaration's instance is an entry of its own, just inside
/// the declaration. Indices count from the outermost entry.
///
/// A scope's children share its stack: each pushes onto it without copying it, so a chain of n places holds n entries,
/// where a copy per place held n²/2. Its nodes are released through `DeferredRelease`, since a stack is as deep as the tree.
struct ContextStack: Sendable {
	/// One declaration being built.
	struct Entry: Sendable {
		let property: Property
		let propertyID: PropertyID
		let concreteType: TypeDescription
		/// The depth in the tree of the scope that put the entry on the stack, or -1 for the path of the seam whose hole the
		/// enclosing fill fills.
		let depth: Int
		let validatedPropertyClass: PropertyClassID
		let concreteTypeClass: TypeClassID
		/// Whether the entry is the instance of the lazily instantiated declaration just outside it.
		let isInstanceOfEntryOutside: Bool
	}

	init() {}

	/// The stack of the seam path a fill's tree is built beneath, interned now: `propertyStack` and `concreteTypeStack`
	/// innermost first, as `SeamSignature.Hole.fillPropertyStack` holds them.
	init(fillPropertyStack propertyStack: [Property], concreteTypeStack: [TypeDescription], interningIn space: ConstructionInternerSpace) {
		var outerProperty: Property?
		for (property, concreteType) in zip(propertyStack, concreteTypeStack).reversed() {
			let propertyID = space.intern(property)
			let concreteTypeID = space.intern(concreteType)
			pushEntry(Entry(
				property: property,
				propertyID: propertyID,
				concreteType: concreteType,
				depth: -1,
				validatedPropertyClass: space.classID(of: space.asValidatedForDependencyCycles(propertyID)),
				concreteTypeClass: space.classID(of: concreteTypeID),
				isInstanceOfEntryOutside: outerProperty?.asLazilyInstantiatedInstanceProperty == property,
			))
			outerProperty = property
		}
	}

	/// How many entries the stack holds.
	var count: Int {
		innermost?.count ?? 0
	}

	/// The properties of the entries, innermost first.
	var propertiesInnermostFirst: [Property] {
		entriesInnermostFirst.map(\.property)
	}

	/// The concrete types of the entries, innermost first.
	var concreteTypesInnermostFirst: [TypeDescription] {
		entriesInnermostFirst.map(\.concreteType)
	}

	/// Puts `property`, built for `concreteType` by the scope at `depth`, on the stack, and, inside it, its instance where
	/// it is lazily instantiated.
	mutating func push(
		_ property: Property,
		id propertyID: PropertyID,
		concreteType: TypeDescription,
		concreteTypeID: TypeID,
		depth: Int,
		interner: ConstructionInterner,
	) {
		let concreteTypeClass = interner.classID(of: concreteTypeID)
		pushEntry(Entry(
			property: property,
			propertyID: propertyID,
			concreteType: concreteType,
			depth: depth,
			validatedPropertyClass: interner.classID(of: interner.asValidatedForDependencyCycles(propertyID)),
			concreteTypeClass: concreteTypeClass,
			isInstanceOfEntryOutside: false,
		))
		if let lazilyInstantiatedProperty = interner.lazilyInstantiated(propertyID), let instanceProperty = property.asLazilyInstantiatedInstanceProperty {
			let instancePropertyID = interner.instance(of: lazilyInstantiatedProperty)
			pushEntry(Entry(
				property: instanceProperty,
				propertyID: instancePropertyID,
				concreteType: concreteType,
				depth: depth,
				validatedPropertyClass: interner.classID(of: interner.asValidatedForDependencyCycles(instancePropertyID)),
				concreteTypeClass: concreteTypeClass,
				isInstanceOfEntryOutside: true,
			))
		}
	}

	/// This stack, with no scope closing a cycle on an entry it holds now: a scope built beneath it that repeats one of
	/// them is built as it is where nothing above it builds that declaration, and closes only on what is pushed from here
	/// on. Every other read of the stack answers alike.
	var closingNoCycleOnItsEntries: ContextStack {
		var stack = self
		stack.outermostEntryCountClosingNoCycle = count
		return stack
	}

	/// The entry a scope that builds the property `propertyID` names for the concrete type `concreteTypeID` names repeats,
	/// when it closes a cycle, with its index: the innermost entry of the same property as cycle validation sees it, built
	/// for the same concrete type, and, where that entry is a lazily instantiated declaration's instance, the declaration,
	/// which the same scope put on the stack just outside it. Never one of the outermost entries no scope closes on
	/// (`closingNoCycleOnItsEntries`).
	func entryClosedOn(byPropertyID propertyID: PropertyID, concreteTypeID: TypeID, interner: ConstructionInterner) -> (entry: Entry, index: Int)? {
		let validatedPropertyClass = interner.classID(of: interner.asValidatedForDependencyCycles(propertyID))
		let concreteTypeClass = interner.classID(of: concreteTypeID)
		guard count > Self.entriesWalkedWithoutIndex else {
			return Self.entryClosedOn(walkingFrom: innermost, validatedPropertyClass: validatedPropertyClass, concreteTypeClass: concreteTypeClass, outermostEntryCountClosingNoCycle: outermostEntryCountClosingNoCycle)
		}
		// The innermost entry of the key, or none: an entry no scope closes on hides no entry inside it, which would be
		// the innermost.
		let key = ClosedOnIndex.key(validatedPropertyClass: validatedPropertyClass, concreteTypeClass: concreteTypeClass)
		guard let closedOn = closedOnIndex?.closedOn(byKey: key), closedOn.foundEntryCount > outermostEntryCountClosingNoCycle else { return nil }
		return (closedOn.entry, closedOn.index)
	}

	/// How deep a stack `entryClosedOn` walks rather than looks up: a stack this deep or shallower keeps no index, so a
	/// push onto it costs one node, and a run whose stacks are shallow pays nothing for the index. The push that makes a
	/// stack deeper indexes every entry it holds, once, and each push onto that stack after it one entry. A lookup walks
	/// at most this many entries.
	private static let entriesWalkedWithoutIndex = 32

	/// What `entryClosedOn` answers from the entries `node` and those outside it hold, walking them innermost first.
	private static func entryClosedOn(
		walkingFrom node: Node?,
		validatedPropertyClass: PropertyClassID,
		concreteTypeClass: TypeClassID,
		outermostEntryCountClosingNoCycle: Int,
	) -> (entry: Entry, index: Int)? {
		var node = node
		while let current = node, current.count > outermostEntryCountClosingNoCycle, current.entry.validatedPropertyClass != validatedPropertyClass || current.entry.concreteTypeClass != concreteTypeClass {
			node = current.outer
		}
		guard let found = node, found.count > outermostEntryCountClosingNoCycle else { return nil }
		// An entry and its instance are pushed together, so a scope that repeats the instance closes on the declaration
		// outside it, which closes cycles too.
		guard found.entry.isInstanceOfEntryOutside, let outer = found.outer else {
			return (found.entry, found.count - 1)
		}
		return (outer.entry, outer.count - 1)
	}

	private var entriesInnermostFirst: [Entry] {
		var entries = [Entry]()
		var node = innermost
		while let current = node {
			entries.append(current.entry)
			node = current.outer
		}
		return entries
	}

	private mutating func pushEntry(_ entry: Entry) {
		let node = Node(entry: entry, outer: innermost)
		innermost = node
		guard node.count > Self.entriesWalkedWithoutIndex else { return }
		if node.count == Self.entriesWalkedWithoutIndex + 1 {
			// Outermost first, so that each key holds its innermost entry's answer.
			for indexedNode in nodesInnermostFirst.reversed() {
				index(indexedNode)
			}
		} else {
			index(node)
		}
	}

	private var nodesInnermostFirst: [Node] {
		var nodes = [Node]()
		var node = innermost
		while let current = node {
			nodes.append(current)
			node = current.outer
		}
		return nodes
	}

	/// Sets what `entryClosedOn` answers for the key of `node`'s entry.
	private mutating func index(_ node: Node) {
		let entry = node.entry
		// An entry and its instance are pushed together, so a scope that repeats the instance closes on the declaration
		// outside it, which closes cycles too.
		let closedOn = if entry.isInstanceOfEntryOutside, let outer = node.outer {
			ClosedOnIndex.ClosedOn(entry: outer.entry, index: outer.count - 1, foundEntryCount: node.count)
		} else {
			ClosedOnIndex.ClosedOn(entry: entry, index: node.count - 1, foundEntryCount: node.count)
		}
		let key = ClosedOnIndex.key(validatedPropertyClass: entry.validatedPropertyClass, concreteTypeClass: entry.concreteTypeClass)
		closedOnIndex = closedOnIndex?.setting(key, to: closedOn) ?? ClosedOnIndex(key: key, closedOn: closedOn)
	}

	/// An entry, and the entries outside it, which every stack pushed onto it shares.
	private final class Node: Sendable {
		init(entry: Entry, outer: Node?) {
			self.entry = entry
			count = (outer?.count ?? 0) + 1
			if count.isMultiple(of: Self.directlyReleasedRunLength) {
				directOuter = nil
				deferredOuter = DeferredReleaseSlot(outer.map { [$0] } ?? [])
			} else {
				directOuter = outer
				deferredOuter = DeferredReleaseSlot([])
			}
		}

		let entry: Entry
		/// How many entries this node and those outside it hold.
		let count: Int

		/// The entry just outside this one.
		var outer: Node? {
			directOuter ?? deferredOuter.value.first
		}

		/// How many nodes in a row release the node outside them directly. Releasing a node releases the run outside it
		/// recursively, so the run's length bounds that recursion; the node that ends a run hands its outer node to
		/// `DeferredRelease` instead, so releasing a chain of any depth never recurses deeper than one run. Deferring every
		/// node's release would cost an allocation and a thread-local lookup per node, which a shallow tree, holding many
		/// short stacks, pays for nothing.
		private static let directlyReleasedRunLength = 64

		/// The node outside this one, unless this node ends a run.
		private let directOuter: Node?
		/// The node outside this one when this node ends a run, and nothing otherwise.
		private let deferredOuter: DeferredReleaseSlot<[Node]>
	}

	private var innermost: Node?
	/// What `entryClosedOn` answers for each key an entry has, the innermost entry's, on a stack deeper than
	/// `entriesWalkedWithoutIndex`, so that a lookup there walks no entry: a place at depth d asks once for each closed-on
	/// read its log holds, which a walk of the stack made d times that. Stacks pushed onto this one share it as they share
	/// its nodes. `nil` on a stack no deeper than that, which a lookup walks.
	private var closedOnIndex: ClosedOnIndex?
	/// How many of the outermost entries no scope closes a cycle on (`closingNoCycleOnItsEntries`): none, nearly always.
	private var outermostEntryCountClosingNoCycle = 0
}

/// A persistent map from an entry's key, its validated property class and concrete type class, to what
/// `ContextStack.entryClosedOn` answers for it: a hash array mapped trie, each key's 64-bit hash read five bits per
/// level. Setting a key copies the nodes on its path only, at most 13 and about log₃₂ of the keys, and leaves this map
/// as it was, so a stack and every stack pushed onto it each hold their own. The hash is a bijection of the key, so two
/// keys never share one, and no leaf compares keys. Holds one `ClosedOn` per entry pushed, for as long as a stack that
/// holds the entry lives, as `ContextStack`'s nodes are; it holds no node, so releasing a stack recurses no deeper here
/// than the trie's depth.
struct ClosedOnIndex: Sendable {
	/// What a lookup answers: the entry a scope closes on, its index from the outermost entry, and how many entries the
	/// stack held once the entry of the key was pushed, which the outermost entries no scope closes on are compared with.
	final class ClosedOn: Sendable {
		init(entry: ContextStack.Entry, index: Int, foundEntryCount: Int) {
			self.entry = entry
			self.index = index
			self.foundEntryCount = foundEntryCount
		}

		let entry: ContextStack.Entry
		let index: Int
		let foundEntryCount: Int
	}

	/// The key of an entry of `validatedPropertyClass` built for `concreteTypeClass`, hashed.
	static func key(validatedPropertyClass: PropertyClassID, concreteTypeClass: TypeClassID) -> UInt64 {
		// SplitMix64's finalizer, a bijection on 64 bits, spreads the two dense class IDs over the levels.
		var hash = UInt64(UInt32(bitPattern: validatedPropertyClass.raw)) << 32 | UInt64(UInt32(bitPattern: concreteTypeClass.raw))
		hash = (hash ^ (hash >> 30)) &* 0xBF58476D1CE4E5B9
		hash = (hash ^ (hash >> 27)) &* 0x94D049BB133111EB
		return hash ^ (hash >> 31)
	}

	/// What was last set for `key`, or `nil`.
	func closedOn(byKey key: UInt64) -> ClosedOn? {
		Self.closedOn(byKey: key, in: root, at: 0)
	}

	/// What was last set for `key` in the trie `node` roots at the level `shift` reads. Recurses once per level, at most
	/// 13 deep, whatever the stack's depth.
	private static func closedOn(byKey key: UInt64, in node: TrieNode, at shift: UInt64) -> ClosedOn? {
		let bit = bit(of: key, at: shift)
		guard node.bitmap & bit != 0 else { return nil }
		switch node.slots[node.position(of: bit)] {
		case let .leaf(leafKey, closedOn):
			return leafKey == key ? closedOn : nil
		case let .branch(child):
			return closedOn(byKey: key, in: child, at: shift + bitsPerLevel)
		}
	}

	/// This map with `key` set to `closedOn`.
	func setting(_ key: UInt64, to closedOn: ClosedOn) -> ClosedOnIndex {
		ClosedOnIndex(root: Self.node(root, setting: key, to: closedOn, at: 0))
	}

	/// A map that holds `key` alone, set to `closedOn`.
	init(key: UInt64, closedOn: ClosedOn) {
		root = Self.node(nil, setting: key, to: closedOn, at: 0)
	}

	private init(root: TrieNode) {
		self.root = root
	}

	private enum Slot: Sendable {
		case leaf(key: UInt64, closedOn: ClosedOn)
		case branch(TrieNode)
	}

	private final class TrieNode: Sendable {
		init(bitmap: UInt32, slots: [Slot]) {
			self.bitmap = bitmap
			self.slots = slots
		}

		/// The slots this node holds, one bit for each of the 32 values a level's five bits can take.
		let bitmap: UInt32
		/// One slot for each bit of `bitmap`, in bit order.
		let slots: [Slot]

		func position(of bit: UInt32) -> Int {
			(bitmap & (bit &- 1)).nonzeroBitCount
		}
	}

	private static let bitsPerLevel: UInt64 = 5

	private static func bit(of key: UInt64, at shift: UInt64) -> UInt32 {
		UInt32(1) << UInt32(truncatingIfNeeded: (key >> shift) & 31)
	}

	private static func node(_ node: TrieNode?, setting key: UInt64, to closedOn: ClosedOn, at shift: UInt64) -> TrieNode {
		let bit = Self.bit(of: key, at: shift)
		guard let node else {
			return TrieNode(bitmap: bit, slots: [.leaf(key: key, closedOn: closedOn)])
		}
		let position = node.position(of: bit)
		var slots = node.slots
		guard node.bitmap & bit != 0 else {
			slots.insert(.leaf(key: key, closedOn: closedOn), at: position)
			return TrieNode(bitmap: node.bitmap | bit, slots: slots)
		}
		switch slots[position] {
		case let .leaf(leafKey, leafClosedOn):
			slots[position] = if leafKey == key {
				.leaf(key: key, closedOn: closedOn)
			} else {
				.branch(Self.node(Self.node(nil, setting: leafKey, to: leafClosedOn, at: shift + bitsPerLevel), setting: key, to: closedOn, at: shift + bitsPerLevel))
			}
		case let .branch(child):
			slots[position] = .branch(Self.node(child, setting: key, to: closedOn, at: shift + bitsPerLevel))
		}
		return TrieNode(bitmap: node.bitmap, slots: slots)
	}

	private let root: TrieNode
}
