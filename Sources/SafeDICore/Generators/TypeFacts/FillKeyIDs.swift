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

/// A fill's key (`ScopeGenerator.fillKey(of:)`) or a dispatcher's key (`ScopeGenerator.FillDispatcher.key(of:returnsBuilderStruct:)`),
/// as one world numbers it: its position in the world's `fillKeyTexts`, which the world gives each key once, as its walk
/// meets it. Two IDs of one world are equal exactly when their texts are, so a set or dictionary of a world's keys hashes
/// and compares an integer where the text was hashed byte by byte; an ID means nothing in another world.
struct FillKeyID: Hashable, Comparable, Sendable {
	init(_ raw: Int32) {
		self.raw = raw
	}

	let raw: Int32

	static func < (lhs: FillKeyID, rhs: FillKeyID) -> Bool {
		lhs.raw < rhs.raw
	}
}

extension TypeFactsGraph {
	/// The ID of `fill`'s key, which the world's fill columns hold.
	func fillKeyID(of fill: TypeFactsFill) -> FillKeyID {
		FillKeyID(fill.key)
	}

	/// The ID of the key spelled `text`, or `nil` where no fill or dispatcher of the world has it: one dictionary lookup,
	/// for a reader that starts from a key's text, such as a hole's (`SeamSignature.Hole.fillKey`).
	func fillKeyID(ofText text: String) -> FillKeyID? {
		fillKeyIDsByText[text].map(FillKeyID.init)
	}

	/// The text of the key `id` names, which only emitted code and diagnostics read.
	func fillKeyText(of id: FillKeyID) -> String {
		fillKeyTexts[Int(id.raw)]
	}
}

/// A set of one world's fill keys, by its number in a `FillKeySets`: equal sets have one number.
struct FillKeySetID: Hashable, Sendable {
	fileprivate init(_ raw: Int32) {
		self.raw = raw
	}

	let raw: Int32
}

/// Sets of one world's fill keys, each numbered once, so that a set hashes and compares as one integer however many keys it
/// holds: the keys of the fills of every call a declaration is inside, which a walk into nested fills grows one call at a
/// time (`TypeFactsGraph.fillReentryHidings`). Adding keys to a set is remembered, so a walk that adds a call's keys to
/// the same set again finds the set without building it.
struct FillKeySets {
	init() {
		members = [[]]
		idByMembers = [[]: 0]
	}

	/// The set that holds no key.
	static let empty = FillKeySetID(0)

	/// The set that holds `set`'s keys and `keys`.
	mutating func inserting(_ keys: [FillKeyID], into set: FillKeySetID) -> FillKeySetID {
		var result = set
		for key in keys {
			result = inserting(key, into: result)
		}
		return result
	}

	/// The set that holds `set`'s keys and `key`.
	mutating func inserting(_ key: FillKeyID, into set: FillKeySetID) -> FillKeySetID {
		let step = Step(set: set.raw, key: key.raw)
		if let known = setAfterStep[step] {
			return FillKeySetID(known)
		}
		var keys = members[Int(set.raw)]
		let position = Self.position(of: key, in: keys)
		let result: FillKeySetID
		if position < keys.count, keys[position] == key {
			result = set
		} else {
			keys.insert(key, at: position)
			result = id(of: keys)
		}
		setAfterStep[step] = result.raw
		return result
	}

	/// Whether `set` holds `key`.
	func contains(_ key: FillKeyID, in set: FillKeySetID) -> Bool {
		let keys = members[Int(set.raw)]
		let position = Self.position(of: key, in: keys)
		return position < keys.count && keys[position] == key
	}

	/// The keys `set` holds, in ID order.
	func keys(of set: FillKeySetID) -> [FillKeyID] {
		members[Int(set.raw)]
	}

	/// The position of the first of `keys`, which are sorted, that is not below `key`.
	private static func position(of key: FillKeyID, in keys: [FillKeyID]) -> Int {
		var low = 0
		var high = keys.count
		while low < high {
			let middle = (low + high) / 2
			if keys[middle] < key {
				low = middle + 1
			} else {
				high = middle
			}
		}
		return low
	}

	private mutating func id(of keys: [FillKeyID]) -> FillKeySetID {
		if let known = idByMembers[keys] {
			return FillKeySetID(known)
		}
		let id = Int32(members.count)
		members.append(keys)
		idByMembers[keys] = id
		return FillKeySetID(id)
	}

	/// A set and a key added to it.
	private struct Step: Hashable {
		let set: Int32
		let key: Int32
	}

	/// Each set's keys, sorted, by the set's number.
	private var members: [[FillKeyID]]
	private var idByMembers: [[FillKeyID]: Int32]
	private var setAfterStep = [Step: Int32]()
}
