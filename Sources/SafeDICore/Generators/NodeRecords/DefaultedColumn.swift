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

/// A value for each of `count` positions, every one `defaultValue` until it is set: the storage is made the first time a
/// position is set, so a world that never sets one makes nothing. A world's walk keeps many such columns, one per
/// variant, that only a world with a cycle or another rare shape writes, and a module of many small seam worlds made one
/// of each for every seam.
struct DefaultedColumn<Element>: RandomAccessCollection {
	init(repeating defaultValue: Element, count: Int) {
		self.defaultValue = defaultValue
		self.count = count
	}

	let count: Int

	var startIndex: Int {
		0
	}

	var endIndex: Int {
		count
	}

	subscript(position: Int) -> Element {
		storage.isEmpty ? defaultValue : storage[position]
	}

	/// Changes the value at `position` in place, making the storage first where nothing was set.
	@discardableResult
	mutating func update<Result>(_ position: Int, _ change: (inout Element) throws -> Result) rethrows -> Result {
		if storage.isEmpty {
			storage = Array(repeating: defaultValue, count: count)
		}
		return try change(&storage[position])
	}

	/// Sets the value at `position`.
	mutating func set(_ position: Int, to value: Element) {
		update(position) { $0 = value }
	}

	private let defaultValue: Element
	private var storage = [Element]()
}

extension DefaultedColumn: Sendable where Element: Sendable {}
