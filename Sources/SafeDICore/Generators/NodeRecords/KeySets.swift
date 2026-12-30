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

/// Sets of numbered keys, each kept once, so that equal sets have one ID. A set is a binary tree over the numbers whose
/// halves are sets too, shared with every set that holds the same numbers there: a call adds its keys to the set above it,
/// and two routes meet, in steps that grow with the logarithm of the keys, since the answer for each pair of halves is kept.
struct KeySets: Sendable {
	init(keyCount: Int) {
		height = Self.height(keyCount: keyCount)
	}

	typealias ID = Int

	/// The empty set, at any height.
	static let empty: ID = 0

	/// How many numbers each set holds.
	private(set) var counts = [0, 1]

	/// The lower and the upper half of each set; the first two are the empty set and the set of one number, which have none.
	private(set) var halves = [Halves(lower: Self.empty, upper: Self.empty), Halves(lower: Self.empty, upper: Self.empty)]

	/// How many sets were looked at.
	private(set) var work = 0

	/// How many sets, beside the two that every one is made of, and unions of two were made.
	var madeCount: Int {
		halves.count - 2 + unionByPair.count
	}

	struct Halves {
		let lower: ID
		let upper: ID
	}

	/// Whether the set holds `number`, where `halves` are those of sets of `keyCount` numbers.
	static func holds(_ number: Int, in set: ID, keyCount: Int, halves: [Halves]) -> Bool {
		var half = set
		for bit in (0..<height(keyCount: keyCount)).reversed() {
			half = number >> bit & 1 == 0 ? halves[half].lower : halves[half].upper
		}
		return half != empty
	}

	mutating func set(of numbers: [Int]) -> ID {
		numbers.reduce(Self.empty) { set, number in
			var half = Self.numberItself
			for bit in 0..<height {
				half = number >> bit & 1 == 0 ? self.set(of: Halves(lower: half, upper: Self.empty)) : self.set(of: Halves(lower: Self.empty, upper: half))
			}
			return union(set, half)
		}
	}

	mutating func union(_ set: ID, _ other: ID) -> ID {
		work += 1
		guard set != other, other != Self.empty else { return set }
		guard set != Self.empty else { return other }
		let pair = NumberPair(min(set, other), max(set, other))
		if let union = unionByPair[pair] {
			return union
		} else {
			let (halves, otherHalves) = (halves[set], halves[other])
			let made = self.set(of: Halves(lower: union(halves.lower, otherHalves.lower), upper: union(halves.upper, otherHalves.upper)))
			unionByPair[pair] = made
			return made
		}
	}

	/// The keys in both sets, where `nil` stands for no route and so leaves out none.
	mutating func common(_ set: ID?, _ other: ID?) -> ID? {
		guard let set, let other else {
			return set ?? other
		}
		return intersection(set, other)
	}

	/// The set of the one number a tree of no height holds.
	private static let numberItself: ID = 1

	/// How many halvings lead from a set of `keyCount` numbers to one number.
	private static func height(keyCount: Int) -> Int {
		Int.bitWidth - max(0, keyCount - 1).leadingZeroBitCount
	}

	private let height: Int
	private var setByHalves = [NumberPair: ID]()
	private var unionByPair = [NumberPair: ID]()
	private var intersectionByPair = [NumberPair: ID]()

	/// The sets are of one height, so both are the set of the number itself where one is, and the recursion ends there; it is
	/// as deep as the tree is high.
	mutating func intersection(_ set: ID, _ other: ID) -> ID {
		work += 1
		guard set != other else { return set }
		guard set != Self.empty, other != Self.empty else { return Self.empty }
		let pair = NumberPair(min(set, other), max(set, other))
		if let intersection = intersectionByPair[pair] {
			return intersection
		} else {
			let (halves, otherHalves) = (halves[set], halves[other])
			let made = self.set(of: Halves(lower: intersection(halves.lower, otherHalves.lower), upper: intersection(halves.upper, otherHalves.upper)))
			intersectionByPair[pair] = made
			return made
		}
	}

	private mutating func set(of halves: Halves) -> ID {
		guard halves.lower != Self.empty || halves.upper != Self.empty else { return Self.empty }
		let pair = NumberPair(halves.lower, halves.upper)
		if let set = setByHalves[pair] {
			return set
		} else {
			let set = self.halves.count
			self.halves.append(halves)
			counts.append(counts[halves.lower] + counts[halves.upper])
			setByHalves[pair] = set
			return set
		}
	}
}

/// Sets of the keys of fills (`ScopeGenerator.fillKey(of:)`), those around a place or a call: a set refers to the ones it is
/// joined from (`KeySets`), so the fills around each of many fills inside each other are not listed again for each.
struct FillKeySets: Sendable {
	/// - Parameter fillCount: How many fills the world has whose keys the sets hold.
	init(fillCount: Int) {
		keyCount = fillCount
		sets = KeySets(keyCount: fillCount)
	}

	/// How many keys were numbered, and sets and their unions made. Asking for one again is a look-up for a step that its caller
	/// takes and counts.
	var work: Int {
		numberByKey.count + sets.madeCount
	}

	/// The set of the keys of `fillEdges`, the fills of `call`.
	mutating func set(ofFills fillEdges: [TypeFactsGraph.ReentryFillEdge], of call: DeclarationID) -> KeySets.ID {
		if let known = setByCall[call] {
			return known
		} else {
			let set = set(of: fillEdges.map(\.key))
			setByCall[call] = set
			return set
		}
	}

	mutating func set(of keys: some Sequence<String>) -> KeySets.ID {
		sets.set(of: keys.map { key in
			if let number = numberByKey[key] {
				return number
			} else {
				numberByKey[key] = numberByKey.count
				return numberByKey.count - 1
			}
		})
	}

	mutating func union(_ set: KeySets.ID, _ other: KeySets.ID) -> KeySets.ID {
		sets.union(set, other)
	}

	func holds(_ key: String, in set: KeySets.ID) -> Bool {
		numberByKey[key].map { KeySets.holds($0, in: set, keyCount: keyCount, halves: sets.halves) } ?? false
	}

	// MARK: Private

	private let keyCount: Int
	private var numberByKey = [String: Int]()
	private var sets: KeySets
	private var setByCall = [DeclarationID: KeySets.ID]()
}
