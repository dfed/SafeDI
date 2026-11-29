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

import Testing
@testable import SafeDICore

struct PersistentMapTests {
	@Test
	func subscript_answersAsDictionaryDoes_whenThousandsOfEntriesAreSetReplacedAndRemoved() {
		var map = PersistentMap<String, Int>()
		var dictionary = [String: Int]()
		var random = SeededRandom(seed: 7)
		for step in 0..<5_000 {
			let key = "key\(random.next(below: 700))"
			if random.next(below: 4) == 0 {
				map[key] = nil
				dictionary[key] = nil
			} else {
				map[key] = step
				dictionary[key] = step
			}
		}

		#expect(map.count == dictionary.count)
		#expect(map.isEmpty == dictionary.isEmpty)
		for index in 0..<700 {
			#expect(map["key\(index)"] == dictionary["key\(index)"])
		}
	}

	@Test
	func subscript_leavesTheMapItWasCopiedFromAlone_whenTheCopyAddsReplacesAndRemoves() {
		var outer = PersistentMap<String, Int>()
		for index in 0..<100 {
			outer["key\(index)"] = index
		}
		var inner = outer
		inner["key100"] = 100
		inner["key0"] = -1
		inner["key1"] = nil

		#expect(outer.count == 100)
		#expect(outer["key0"] == 0)
		#expect(outer["key1"] == 1)
		#expect(outer["key100"] == nil)
		#expect(inner.count == 100)
		#expect(inner["key0"] == -1)
		#expect(inner["key1"] == nil)
		#expect(inner["key100"] == 100)
	}

	@Test
	func subscript_keepsEveryKey_whenKeysShareTheirWholeHash() {
		var map = PersistentMap<CollidingKey, Int>()
		let keys = (0..<4).map { CollidingKey(id: $0, bucket: 1) }
		for key in keys {
			map[key] = key.id
		}
		map[keys[2]] = 20
		let other = CollidingKey(id: 9, bucket: 2)
		map[other] = 9

		#expect(map.count == 5)
		#expect(keys.map { map[$0] } == [0, 1, 20, 3])
		#expect(map[other] == 9)
		#expect(map[CollidingKey(id: 5, bucket: 1)] == nil)
	}

	@Test
	func subscript_keepsEveryKey_whenKeysOfOtherHashesReachTheSlotOfKeysSharingTheirWholeHash() {
		var map = PersistentMap<CollidingKey, Int>()
		let sharing = (0..<3).map { CollidingKey(id: $0, bucket: 0) }
		for key in sharing {
			map[key] = key.id
		}
		// A thousand other hashes: the chance that none shares the sharing keys' first digit, and so none splits their slot,
		// is (31/32)^1000, below 10^-13.
		let others = (1...1_000).map { CollidingKey(id: 1_000 + $0, bucket: $0) }
		for key in others {
			map[key] = key.id
		}

		#expect(map.count == 1_003)
		#expect(sharing.map { map[$0] } == [0, 1, 2])
		#expect(others.allSatisfy { map[$0] == $0.id })
	}

	@Test
	func init_holdsEachEntry_whenMadeFromDictionaryLiteral() {
		let map: PersistentMap = ["a": 1, "b": 2]

		#expect(map.count == 2)
		#expect(map["a"] == 1)
		#expect(map["b"] == 2)
		#expect(map["c"] == nil)
	}

	@Test
	func subscript_removesFromKeysSharingTheirWholeHash_untilOneIsLeft() {
		var map = PersistentMap<CollidingKey, Int>()
		let keys = (0..<3).map { CollidingKey(id: $0, bucket: 1) }
		for key in keys {
			map[key] = key.id
		}
		map[CollidingKey(id: 5, bucket: 1)] = nil
		let afterMissingRemoval = map.count
		map[keys[0]] = nil
		let afterFirstRemoval = keys.map { map[$0] }
		map[keys[1]] = nil

		#expect(afterMissingRemoval == 3)
		#expect(afterFirstRemoval == [nil, 1, 2])
		#expect(map.count == 1)
		#expect(keys.map { map[$0] } == [nil, nil, 2])
	}

	@Test
	func subscript_leavesAnEmptyMap_whenEveryKeyIsRemovedOrWasNeverThere() {
		var map = PersistentMap<String, Int>()
		map["missing"] = nil
		let emptyBefore = map.isEmpty
		for index in 0..<64 {
			map["key\(index)"] = index
		}
		for index in 0..<64 {
			map["key\(index)"] = nil
			map["key\(index)"] = nil
			map["other\(index)"] = nil
		}

		#expect(emptyBefore)
		#expect(map.isEmpty)
		#expect(map.isEmpty)
		#expect(map["key0"] == nil)
	}

	@Test
	func contains_answersForEachMember_whenMembersAreInserted() {
		var set = PersistentSet<String>()
		let emptyBefore = set.isEmpty
		for index in 0..<50 {
			set.insert("name\(index)")
		}
		let copy = set
		set.insert("name50")

		#expect(emptyBefore)
		#expect(!set.isEmpty)
		#expect((0...50).allSatisfy { set.contains("name\($0)") })
		#expect(!copy.contains("name50"))
		#expect(!set.contains("name51"))
	}

	// MARK: Private

	/// A key whose hash is its bucket's alone, so keys of one bucket share their whole hash.
	private struct CollidingKey: Hashable, Sendable {
		let id: Int
		let bucket: Int

		func hash(into hasher: inout Hasher) {
			hasher.combine(bucket)
		}
	}

	/// A generator of the same numbers on every run.
	private struct SeededRandom {
		init(seed: UInt64) {
			state = seed
		}

		mutating func next(below bound: Int) -> Int {
			state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
			return Int((state >> 33) % UInt64(bound))
		}

		private var state: UInt64
	}
}
