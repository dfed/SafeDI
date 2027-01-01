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

/// How a module info file spells the names and numbers of its module's body steps (`StoredBodySteps`).
///
/// The bodies of a module's types resemble one another: each of a hundred screens makes, takes and hands on what the others do. So their
/// numbers repeat those of an earlier body, or go on counting where it stopped, and their names are made of the same few words, often with a
/// number behind them. So each word is written once, a name is the numbers of its words, and a stretch of numbers that an earlier one
/// foretells is written as where that one is.
extension BinaryWriter {
	/// Writes `names` by their words, each of which is written once, whatever its capital and the number at its end.
	mutating func writeNamesByWord(_ names: [String]) {
		var stems = [String]()
		var positionByStem = [String: Int]()
		var numbers = [Int]()
		for name in names {
			let words = name.utf8.split(separator: NameWord.space, omittingEmptySubsequences: false).map(NameWord.init)
			numbers.append(words.count)
			for word in words {
				let position = positionByStem[word.stem] ?? stems.count
				if position == stems.count {
					positionByStem[word.stem] = position
					stems.append(word.stem)
				}
				numbers.append(position << 1 | (word.isCapitalized ? 1 : 0))
				if let number = word.number {
					numbers.append(number)
				}
			}
		}
		writeUnsigned(UInt64(stems.count))
		stems.forEach { write($0) }
		writeNumbersByRepetition(numbers)
	}

	/// Writes `numbers`, leaving out what earlier ones foretell.
	mutating func writeNumbersByRepetition(_ numbers: [Int]) {
		writeUnsigned(UInt64(numbers.count))
		var search = RepetitionSearch(in: numbers)
		var firstUnwritten = 0
		var position = 0
		while position < numbers.count {
			if let repetition = search.repetition(at: position) {
				writeEach(of: numbers[firstUnwritten..<position])
				writeHeader(repetition.isCountingOn ? .countingOn : .repeated, count: repetition.count)
				writeUnsigned(UInt64(repetition.distance))
				position += repetition.count
				firstUnwritten = position
			} else {
				position += 1
			}
		}
		writeEach(of: numbers[firstUnwritten...])
	}

	/// Writes numbers that nothing foretells, two small ones to a byte where several follow one another.
	private mutating func writeEach(of numbers: ArraySlice<Int>) {
		var remaining = numbers
		while !remaining.isEmpty {
			let small = remaining.prefix(while: SmallNumberPair.canHold)
			if small.count >= SmallNumberPair.fewest {
				writeHeader(.pairs, count: small.count)
				for first in stride(from: small.startIndex, to: small.endIndex, by: 2) {
					writeUnsigned(SmallNumberPair(small[first], first + 1 < small.endIndex ? small[first + 1] : 0).byte)
				}
				remaining = remaining[small.endIndex...]
			} else {
				var end = remaining.startIndex
				var smallCount = 0
				while end < remaining.endIndex, smallCount < SmallNumberPair.fewest {
					smallCount = SmallNumberPair.canHold(remaining[end]) ? smallCount + 1 : 0
					end += 1
				}
				if smallCount == SmallNumberPair.fewest {
					end -= smallCount
				}
				writeHeader(.single, count: end - remaining.startIndex)
				remaining[..<end].forEach { write($0) }
				remaining = remaining[end...]
			}
		}
	}

	private mutating func writeHeader(_ kind: NumberStretchKind, count: Int) {
		writeUnsigned(UInt64(count) << 2 | kind.rawValue)
	}
}

extension BinaryReader {
	/// Reads what ``BinaryWriter/writeNamesByWord(_:)`` wrote.
	mutating func readNamesByWord() throws(BinaryDecodingError) -> [String] {
		var stems = [String]()
		for _ in try 0..<readCount() {
			try stems.append(read())
		}
		let numbersOffset = offset
		let numbers = try readNumbersByRepetition()
		var position = 0
		/// The next number, which a malformed file may lack, or have too large or below zero.
		func next(below limit: Int) throws(BinaryDecodingError) -> Int {
			let number = position < numbers.count ? numbers[position] : -1
			guard (0..<limit).contains(number) else {
				throw .sharedValueReferenceOutOfRange(reference: UInt64(bitPattern: Int64(number)), offset: numbersOffset)
			}
			position += 1
			return number
		}
		var names = [String]()
		while position < numbers.count {
			var words = [String]()
			for _ in try 0..<next(below: numbers.count) {
				let reference = try next(below: 2 * stems.count)
				let stem = stems[reference >> 1]
				try words.append(NameWord.word(stem: stem, isCapitalized: reference & 1 == 1, number: NameWord.hasNumber(stem) ? next(below: .max) : nil))
			}
			names.append(words.joined(separator: " "))
		}
		return names
	}

	/// Reads what ``BinaryWriter/writeNumbersByRepetition(_:)`` wrote.
	mutating func readNumbersByRepetition() throws(BinaryDecodingError) -> [Int] {
		let total = try readUnsigned()
		var numbers = [Int]()
		while UInt64(numbers.count) < total {
			let headerOffset = offset
			let header = try readUnsigned()
			let kind = NumberStretchKind(header: header)
			let count = Int(header >> 2)
			// What earlier numbers foretell takes no bytes of its own, so its bound keeps a malformed file from growing without end.
			guard count > 0, UInt64(count) <= total - UInt64(numbers.count), count <= NumberRepetition.most || !kind.isForetold else {
				throw .countExceedsRemainingBytes(count: header >> 2, offset: headerOffset)
			}
			switch kind {
			case .single:
				for _ in 0..<count {
					try numbers.append(read())
				}
			case .pairs:
				for first in stride(from: 0, to: count, by: 2) {
					let pair = try SmallNumberPair(byte: readUnsigned())
					numbers.append(pair.first)
					if first + 1 < count {
						numbers.append(pair.second)
					}
				}
			case .repeated:
				let distance = try readDistance(atMost: numbers.count)
				for _ in 0..<count {
					numbers.append(numbers[numbers.count - distance])
				}
			case .countingOn:
				let distance = try readDistance(atMost: numbers.count / 2)
				for _ in 0..<count {
					numbers.append(NumberRepetition.nextNumber(after: numbers[numbers.count - distance], following: numbers[numbers.count - 2 * distance]))
				}
			}
		}
		return numbers
	}

	private mutating func readDistance(atMost most: Int) throws(BinaryDecodingError) -> Int {
		let distanceOffset = offset
		let distance = try readUnsigned()
		guard distance > 0, distance <= UInt64(most) else {
			throw .sharedValueReferenceOutOfRange(reference: distance, offset: distanceOffset)
		}
		return Int(distance)
	}
}

/// What a stretch of numbers is written as, in the two lowest bits of its header.
private enum NumberStretchKind: UInt64 {
	/// Each number by itself.
	case single
	/// Small numbers, two to a byte.
	case pairs
	/// The numbers that stand a distance before.
	case repeated
	/// Numbers that differ from those a distance before as those do from the ones before them.
	case countingOn

	init(header: UInt64) {
		self = switch (header & 2 == 0, header & 1 == 0) {
		case (true, true): .single
		case (true, false): .pairs
		case (false, true): .repeated
		case (false, false): .countingOn
		}
	}

	var isForetold: Bool {
		switch self {
		case .single, .pairs: false
		case .repeated, .countingOn: true
		}
	}
}

/// A word of a name, without its capital and the number at its end: the type `Logger` and the label `logger` are one word, as are the types
/// `Card1` and `Card2`.
private struct NameWord {
	init(_ bytes: Substring.UTF8View) {
		let digits = bytes.suffix(Self.mostDigits + 1).reversed().prefix { (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) }.count
		// A number that Swift would print otherwise, as `007`, stays a part of the word, and so does one too long for an `Int`.
		if (1...Self.mostDigits).contains(digits), digits == 1 || bytes.suffix(digits).first != UInt8(ascii: "0") {
			number = bytes.suffix(digits).reduce(0) { 10 * $0 + Int($1 - UInt8(ascii: "0")) }
		} else {
			number = nil
		}
		let letters = number == nil ? Array(bytes) : bytes.dropLast(digits) + [Self.space]
		if let first = letters.first, (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains(first) {
			isCapitalized = true
			stem = String(decoding: [first | Self.lowercaseBit] + letters.dropFirst(), as: UTF8.self)
		} else {
			isCapitalized = false
			stem = String(decoding: letters, as: UTF8.self)
		}
	}

	static let space = UInt8(ascii: " ")

	/// The word without its capital, and with a space in place of the number at its end.
	let stem: String
	let isCapitalized: Bool
	let number: Int?

	/// Whether a number stands at the end of the words with `stem`.
	static func hasNumber(_ stem: String) -> Bool {
		stem.utf8.last == space
	}

	/// The word that `init(_:)` takes apart so.
	static func word(stem: String, isCapitalized: Bool, number: Int?) -> String {
		var letters = Array(stem.utf8)
		if let number {
			letters.removeLast()
			letters += Array(String(number).utf8)
		}
		if isCapitalized, let first = letters.first {
			letters[0] = first & ~lowercaseBit
		}
		return String(decoding: letters, as: UTF8.self)
	}

	private static let mostDigits = 9
	/// What tells an ASCII letter's lowercase form from its uppercase one.
	private static let lowercaseBit: UInt8 = 0x20
}

/// Two numbers near zero, as one byte that a variable-length integer doesn't make longer.
private struct SmallNumberPair {
	init(_ first: Int, _ second: Int) {
		self.first = first
		self.second = second
	}

	init(byte: UInt64) {
		first = Int(byte / Self.base) - Self.largest
		second = Int(byte % Self.base) - Self.largest
	}

	/// The fewest that are written so: fewer would take as many bytes with their header.
	static let fewest = 4

	let first: Int
	let second: Int

	var byte: UInt64 {
		UInt64(first + Self.largest) * Self.base + UInt64(second + Self.largest)
	}

	static func canHold(_ number: Int) -> Bool {
		(-largest...largest).contains(number)
	}

	private static let largest = 5
	private static let base: UInt64 = 11
}

/// Numbers that the ones a fixed distance before foretell: as their repetition, or as what comes next where those go on counting.
private struct NumberRepetition {
	/// The most numbers of one repetition. A longer one goes on as the next.
	static let most = 4_096
	/// The fewest that are worth the bytes of a repetition.
	static let fewest = 4

	let count: Int
	let distance: Int
	/// Whether the numbers differ from those `distance` before as those do from the ones before them.
	let isCountingOn: Bool

	/// The number that goes on counting from `earlier` and `number`. It wraps, since a malformed file may hold any numbers.
	static func nextNumber(after number: Int, following earlier: Int) -> Int {
		number &+ (number &- earlier)
	}
}

/// Finds the repetitions of some numbers, asked for from the first position to the last.
///
/// At each position it tries a fixed number of distances at most, and no more once one is long enough. So the work grows like the numbers.
private struct RepetitionSearch {
	init(in numbers: [Int]) {
		self.numbers = numbers
		positionBefore = [Int](repeating: -1, count: numbers.count)
	}

	/// The longest repetition found that starts at `position`, or `nil` where none is worth its bytes.
	mutating func repetition(at position: Int) -> NumberRepetition? {
		noteStarts(before: position)
		guard position + NumberRepetition.fewest <= numbers.count else { return nil }
		var longest = NumberRepetition(count: NumberRepetition.fewest - 1, distance: 0, isCountingOn: false)
		// The same numbers stood where a start with their hash is.
		var start = latestStarts[hashOfStart(at: position)]
		for _ in 0..<Self.mostStarts where start >= 0 && longest.count < Self.longEnough {
			let distance = position - start
			let count = count(from: position) { numbers[$0 - distance] }
			if count > longest.count {
				longest = NumberRepetition(count: count, distance: distance, isCountingOn: false)
			}
			start = positionBefore[start]
		}
		// Names count on a few numbers after another, and a body as far after another as the last repetitions did.
		for distance in 1...Self.mostShortDistance {
			tryCountingOn(from: position, distance: distance, longest: &longest)
		}
		for distance in latestDistances {
			tryCountingOn(from: position, distance: distance, longest: &longest)
		}
		guard longest.count >= NumberRepetition.fewest else { return nil }
		if longest.distance > Self.mostShortDistance, !latestDistances.contains(longest.distance) {
			latestDistances.insert(longest.distance, at: 0)
			latestDistances = Array(latestDistances.prefix(Self.mostLatestDistances))
		}
		return longest
	}

	private let numbers: [Int]
	/// The latest start before the position asked for, by the hash of the numbers there, and for each start the one before it with its hash.
	private var latestStarts = [Int](repeating: -1, count: 1_024)
	private var positionBefore: [Int]
	private var firstUnnoted = 0
	/// The distances of the last repetitions beyond the short ones, no two of them the same.
	private var latestDistances = [Int]()

	private static let mostShortDistance = 32
	private static let mostLatestDistances = 8
	private static let mostStarts = 8
	private static let longEnough = 256

	private func tryCountingOn(from position: Int, distance: Int, longest: inout NumberRepetition) {
		guard 2 * distance <= position, longest.count < Self.longEnough else { return }
		let count = count(from: position) { NumberRepetition.nextNumber(after: numbers[$0 - distance], following: numbers[$0 - 2 * distance]) }
		if count > longest.count {
			longest = NumberRepetition(count: count, distance: distance, isCountingOn: true)
		}
	}

	private mutating func noteStarts(before position: Int) {
		while firstUnnoted < position, firstUnnoted + NumberRepetition.fewest <= numbers.count {
			let hash = hashOfStart(at: firstUnnoted)
			positionBefore[firstUnnoted] = latestStarts[hash]
			latestStarts[hash] = firstUnnoted
			firstUnnoted += 1
		}
	}

	/// A hash of the fewest numbers from `position` on that a repetition takes, below the count of `latestStarts`.
	private func hashOfStart(at position: Int) -> Int {
		var hash = UInt64(0)
		for number in numbers[position..<(position + NumberRepetition.fewest)] {
			hash = (hash ^ UInt64(bitPattern: Int64(number))) &* 0x9E3779B97F4A7C15
			hash ^= hash >> 32
		}
		return Int(hash >> 54)
	}

	private func count(from position: Int, foretold: (Int) -> Int) -> Int {
		var end = position
		while end < numbers.count, end - position < NumberRepetition.most, foretold(end) == numbers[end] {
			end += 1
		}
		return end - position
	}
}
