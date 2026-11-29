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

/// A map from keys to values that a copy with an entry added or removed shares with the map it was made from: a hash
/// trie of 32-way nodes, each immutable, so making the copy builds only the nodes on the path to the key, never copies
/// the whole map. A scope nested n deep adds its own entries to the map of the scopes around it in the time those
/// entries take, where copying a dictionary took the time of every entry around it.
///
/// The map answers by key alone and lists nothing, so no order of its entries, which follows the process's hash seed, can
/// reach output.
///
/// Memory: each map holds its own root and shares every node beneath it with the maps it was made from and the maps made
/// from it, so a node lives as long as any map that reaches it – a scope's map for as long as the scope's generator.
struct PersistentMap<Key: Hashable, Value>: ExpressibleByDictionaryLiteral {
	init() {}

	/// A map of the entries of `dictionary`.
	init(_ dictionary: [Key: Value]) {
		for (key, value) in dictionary {
			self[key] = value
		}
	}

	init(dictionaryLiteral elements: (Key, Value)...) {
		for (key, value) in elements {
			self[key] = value
		}
	}

	/// The map with no entries.
	static var empty: PersistentMap {
		PersistentMap()
	}

	/// The number of entries.
	private(set) var count = 0

	var isEmpty: Bool {
		count == 0
	}

	/// The value of `key`, or nil. Setting a value adds or replaces the entry; setting nil removes it.
	subscript(key: Key) -> Value? {
		get {
			root?.value(of: key, hash: Self.hash(of: key), shift: 0)
		}
		set {
			let hash = Self.hash(of: key)
			if let newValue {
				let (node, added) = (root ?? Node.empty).setting(newValue, of: key, hash: hash, shift: 0)
				root = node
				count += added ? 1 : 0
			} else if let current = root {
				let (node, removed) = current.removing(key, hash: hash, shift: 0)
				root = node
				count -= removed ? 1 : 0
			}
		}
	}

	// MARK: Private

	private var root: Node?

	private static func hash(of key: Key) -> UInt {
		UInt(bitPattern: key.hashValue)
	}

	/// One node of the trie: a slot for each 5-bit digit of a key's hash at this node's depth that some key holds, in
	/// digit order, which `bitmap` lists.
	fileprivate final class Node {
		init(bitmap: UInt32, slots: [Slot]) {
			self.bitmap = bitmap
			self.slots = slots
		}

		static var empty: Node {
			Node(bitmap: 0, slots: [])
		}

		let bitmap: UInt32
		let slots: [Slot]

		func value(of key: Key, hash: UInt, shift: Int) -> Value? {
			guard let (_, slot) = slot(of: hash, shift: shift) else { return nil }
			switch slot {
			case let .entry(entryHash, entryKey, value):
				return entryHash == hash && entryKey == key ? value : nil
			case let .collision(_, entries):
				return entries.first { $0.key == key }?.value
			case let .node(node):
				return node.value(of: key, hash: hash, shift: shift + Self.bitsPerLevel)
			}
		}

		/// This node with `key` set to `value`, and whether the key is new.
		func setting(_ value: Value, of key: Key, hash: UInt, shift: Int) -> (node: Node, added: Bool) {
			let bit = Self.bit(of: hash, shift: shift)
			guard let (index, current) = slot(of: hash, shift: shift) else {
				var slots = slots
				slots.insert(.entry(hash: hash, key: key, value: value), at: index(of: bit))
				return (Node(bitmap: bitmap | bit, slots: slots), true)
			}
			let slot: Slot
			let added: Bool
			switch current {
			case let .entry(entryHash, entryKey, entryValue):
				if entryHash == hash, entryKey == key {
					(slot, added) = (.entry(hash: hash, key: key, value: value), false)
				} else {
					(slot, added) = (Self.splitting(.entry(hash: entryHash, key: entryKey, value: entryValue), holding: [(entryKey, entryValue)], hash: entryHash, from: key, value, hash: hash, shift: shift + Self.bitsPerLevel), true)
				}
			case let .collision(collisionHash, entries):
				if collisionHash == hash {
					var entries = entries
					if let entryIndex = entries.firstIndex(where: { $0.key == key }) {
						entries[entryIndex].value = value
						(slot, added) = (.collision(hash: hash, entries: entries), false)
					} else {
						entries.append((key, value))
						(slot, added) = (.collision(hash: hash, entries: entries), true)
					}
				} else {
					(slot, added) = (Self.splitting(.collision(hash: collisionHash, entries: entries), holding: entries, hash: collisionHash, from: key, value, hash: hash, shift: shift + Self.bitsPerLevel), true)
				}
			case let .node(node):
				let (child, childAdded) = node.setting(value, of: key, hash: hash, shift: shift + Self.bitsPerLevel)
				(slot, added) = (.node(child), childAdded)
			}
			var slots = slots
			slots[index] = slot
			return (Node(bitmap: bitmap, slots: slots), added)
		}

		/// This node without `key`, nil where nothing is left, and whether the key was there.
		func removing(_ key: Key, hash: UInt, shift: Int) -> (node: Node?, removed: Bool) {
			guard let (index, current) = slot(of: hash, shift: shift) else { return (self, false) }
			let slot: Slot?
			switch current {
			case let .entry(entryHash, entryKey, _):
				guard entryHash == hash, entryKey == key else { return (self, false) }
				slot = nil
			case let .collision(collisionHash, entries):
				guard let entryIndex = entries.firstIndex(where: { $0.key == key }) else { return (self, false) }
				var remaining = entries
				remaining.remove(at: entryIndex)
				slot = remaining.count == 1 ? .entry(hash: collisionHash, key: remaining[0].key, value: remaining[0].value) : .collision(hash: collisionHash, entries: remaining)
			case let .node(node):
				let (child, removed) = node.removing(key, hash: hash, shift: shift + Self.bitsPerLevel)
				guard removed else { return (self, false) }
				slot = child.map { .node($0) }
			}
			var slots = slots
			if let slot {
				slots[index] = slot
				return (Node(bitmap: bitmap, slots: slots), true)
			} else {
				slots.remove(at: index)
				return (slots.isEmpty ? nil : Node(bitmap: bitmap & ~Self.bit(of: hash, shift: shift), slots: slots), true)
			}
		}

		// MARK: Private

		private static var bitsPerLevel: Int {
			5
		}

		/// The bit of `bitmap` for the digit of `hash` at `shift`.
		private static func bit(of hash: UInt, shift: Int) -> UInt32 {
			UInt32(1) << UInt32((hash >> UInt(shift)) & 0x1F)
		}

		/// Where the slot of `bit` is, or would be: the number of digits with a slot before it.
		private func index(of bit: UInt32) -> Int {
			(bitmap & (bit &- 1)).nonzeroBitCount
		}

		/// The slot of the digit of `hash` at `shift`, with its index, where the node holds one. The bitmap has a bit set for
		/// each slot, so the slot of a set bit is always there; it is read without indexing, which never traps.
		private func slot(of hash: UInt, shift: Int) -> (index: Int, slot: Slot)? {
			let bit = Self.bit(of: hash, shift: shift)
			let index = index(of: bit)
			guard bitmap & bit != 0, let slot = slots.dropFirst(index).first else { return nil }
			return (index, slot)
		}

		/// A slot that holds `existing`, the slot of `existingEntries`, whose hash is `existingHash`, and the entry of `key`,
		/// whose hash is `hash`, from `shift` on: one collision where every bit of the hashes is spent, else a node with each
		/// where their digits differ.
		private static func splitting(_ existing: Slot, holding existingEntries: [(key: Key, value: Value)], hash existingHash: UInt, from key: Key, _ value: Value, hash: UInt, shift: Int) -> Slot {
			guard shift < UInt.bitWidth else {
				return .collision(hash: hash, entries: existingEntries + [(key, value)])
			}
			let existingBit = bit(of: existingHash, shift: shift)
			let newBit = bit(of: hash, shift: shift)
			if existingBit == newBit {
				return .node(Node(bitmap: existingBit, slots: [splitting(existing, holding: existingEntries, hash: existingHash, from: key, value, hash: hash, shift: shift + bitsPerLevel)]))
			} else {
				let new = Slot.entry(hash: hash, key: key, value: value)
				return .node(Node(bitmap: existingBit | newBit, slots: existingBit < newBit ? [existing, new] : [new, existing]))
			}
		}
	}

	/// What a node holds for one digit: one entry, the entries of keys whose whole hashes are equal, or a node of the next
	/// digit.
	fileprivate enum Slot {
		case entry(hash: UInt, key: Key, value: Value)
		case collision(hash: UInt, entries: [(key: Key, value: Value)])
		case node(Node)
	}
}

extension PersistentMap: Sendable where Key: Sendable, Value: Sendable {}

extension PersistentMap.Node: Sendable where Key: Sendable, Value: Sendable {}

extension PersistentMap.Slot: Sendable where Key: Sendable, Value: Sendable {}

/// A set that a copy with a member added shares with the set it was made from (`PersistentMap`). It answers membership
/// alone, so no order of its members can reach output. Memory: as `PersistentMap`'s.
struct PersistentSet<Member: Hashable> {
	init() {}

	var isEmpty: Bool {
		members.isEmpty
	}

	func contains(_ member: Member) -> Bool {
		members[member] != nil
	}

	mutating func insert(_ member: Member) {
		members[member] = ()
	}

	// MARK: Private

	private var members = PersistentMap<Member, Void>()
}

extension PersistentSet: Sendable where Member: Sendable {}
