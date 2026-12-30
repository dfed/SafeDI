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

/// Labels, each numbered by the order it is first asked for, so that a set of them is a bit for each (`NumberedLabels`). The
/// numbers say nothing about the labels, so nothing that SafeDI writes follows their order.
struct LabelNumbers {
	mutating func number(of label: String) -> Int {
		if let known = numberByLabel[label] {
			return known
		} else {
			let number = numberByLabel.count
			numberByLabel[label] = number
			labels.append(label)
			return number
		}
	}

	/// The labels by their numbers.
	private(set) var labels = [String]()
	private var numberByLabel = [String: Int]()
}

/// A set of labels by their numbers (`LabelNumbers`). The sites of a loop each ask every frame of their route which of the loop’s
/// labels they aren’t told of yet, and such a question reads a word for each 64 labels instead of hashing every one.
struct NumberedLabels: Hashable {
	/// - Returns: Whether the set lacked `number`.
	@discardableResult
	mutating func insert(_ number: Int) -> Bool {
		let (word, bit) = (number / 64, UInt64(1) << UInt64(number % 64))
		if word >= words.count {
			words += [UInt64](repeating: 0, count: word + 1 - words.count)
		}
		let isNew = words[word] & bit == 0
		words[word] |= bit
		return isNew
	}

	mutating func formUnion(_ other: Self) {
		if other.words.count > words.count {
			words += [UInt64](repeating: 0, count: other.words.count - words.count)
		}
		for (index, word) in other.words.enumerated() {
			words[index] |= word
		}
	}

	func contains(_ number: Int) -> Bool {
		number / 64 < words.count && words[number / 64] & (1 << UInt64(number % 64)) != 0
	}

	/// The labels of the set that `other` lacks.
	func subtracting(_ other: Self) -> Self {
		var rest = self
		for index in words.indices.prefix(other.words.count) {
			rest.words[index] &= ~other.words[index]
		}
		while rest.words.last == 0 {
			rest.words.removeLast()
		}
		return rest
	}

	/// How many labels of the set `other` lacks.
	func count(notIn other: Self) -> Int {
		var count = 0
		for (index, word) in words.enumerated() {
			count += (word & ~(index < other.words.count ? other.words[index] : 0)).nonzeroBitCount
		}
		return count
	}

	/// The numbers of the set that `other` lacks.
	func numbers(notIn other: Self) -> [Int] {
		words.indices.flatMap { index in
			let word = words[index] & ~(index < other.words.count ? other.words[index] : 0)
			return (0..<64).filter { word & (1 << UInt64($0)) != 0 }.map { index * 64 + $0 }
		}
	}

	func isSubset(of other: Self) -> Bool {
		words.indices.allSatisfy { index in
			words[index] & ~(index < other.words.count ? other.words[index] : 0) == 0
		}
	}

	private var words = [UInt64]()
}
