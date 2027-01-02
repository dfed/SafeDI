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

/// A hash table for a key type of one table's own.
///
/// The first use of a `Dictionary` or `Set` with a new key type makes the Swift runtime search every protocol conformance
/// of the tool, half a million instructions or more in each run whatever the module's size, because the type of its storage
/// can only be made from the key's `Hashable` conformance. The arrays that hold this table ask for no conformance, so a
/// table that every library module fills costs a small module nothing but its entries. A table keyed by a type that others
/// use too stays a `Dictionary`.
///
/// Keys are numbered in the order they are first given a value and none is ever removed, so reading the table through in
/// that order gives the same result on every run.
struct TableByKey<Key, Value> {
	/// The keys, in the order they were first given a value.
	private(set) var keys = [Key]()
	/// The value of each key.
	private(set) var values = [Value]()
	/// The hash of each key. A table that grows reads them in place of the keys, which can be costly to hash.
	private var hashes = [Int]()
	/// For each slot the position of its key among ``keys``, or -1. Their number is a power of two, and at least half of them
	/// are empty.
	private var positionBySlot = [Int32]()
}

extension TableByKey: Sendable where Key: Sendable, Value: Sendable {}

extension TableByKey where Key: Hashable {
	subscript(key: Key) -> Value? {
		position(of: key, hash: key.hashValue).map { values[$0] }
	}

	/// The value of `key`, which a write gives `defaultValue` first where it has none.
	subscript(key: Key, default defaultValue: @autoclosure () -> Value) -> Value {
		get {
			self[key] ?? defaultValue()
		}
		_modify {
			let hash = key.hashValue
			let position = position(of: key, hash: hash) ?? append(key, hash: hash, value: defaultValue())
			yield &values[position]
		}
	}

	/// Gives `key` the value `value`, in place of the one it has when it has one.
	mutating func setValue(_ value: Value, for key: Key) {
		let hash = key.hashValue
		if let position = position(of: key, hash: hash) {
			values[position] = value
		} else {
			_ = append(key, hash: hash, value: value)
		}
	}

	private func position(of key: Key, hash: Int) -> Int? {
		guard !positionBySlot.isEmpty else { return nil }
		let position = positionBySlot[slot(hash: hash) { position in hashes[position] == hash && keys[position] == key }]
		return position < 0 ? nil : Int(position)
	}

	/// Adds `key`, which the table doesn't hold, and returns its position.
	private mutating func append(_ key: Key, hash: Int, value: Value) -> Int {
		if (keys.count + 1) * 2 > positionBySlot.count {
			positionBySlot = [Int32](repeating: -1, count: max(positionBySlot.count * 2, 16))
			for (position, hash) in hashes.enumerated() {
				positionBySlot[emptySlot(hash: hash)] = Int32(position)
			}
		}
		let position = keys.count
		positionBySlot[emptySlot(hash: hash)] = Int32(position)
		keys.append(key)
		hashes.append(hash)
		values.append(value)
		return position
	}

	/// The first empty slot for a key with `hash`.
	private func emptySlot(hash: Int) -> Int {
		slot(hash: hash) { _ in false }
	}

	/// The slot of the key with `hash` whose position `isKey` accepts, or the empty one it belongs in.
	private func slot(hash: Int, where isKey: (Int) -> Bool) -> Int {
		var slot = hash & (positionBySlot.count - 1)
		while positionBySlot[slot] >= 0, !isKey(Int(positionBySlot[slot])) {
			slot = (slot + 1) & (positionBySlot.count - 1)
		}
		return slot
	}
}

extension TableByKey where Key: Hashable, Value == Void {
	/// Adds `key`, and returns whether the table lacked it.
	mutating func insert(_ key: Key) -> Bool {
		let hash = key.hashValue
		guard position(of: key, hash: hash) == nil else { return false }
		_ = append(key, hash: hash, value: ())
		return true
	}
}
