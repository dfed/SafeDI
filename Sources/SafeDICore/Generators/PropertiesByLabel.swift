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

/// Properties, each once. A label has few of them, mostly one, so the properties of one label are compared with one another
/// rather than hashed, which would read each type’s whole name.
struct PropertiesByLabel {
	init(_ properties: some Sequence<Property> = []) {
		for property in properties {
			insert(property)
		}
	}

	func contains(_ property: Property) -> Bool {
		if let first = firstByLabel[property.label] {
			first == property || (!furtherByLabel.isEmpty && furtherByLabel[property.label]?.contains(property) == true)
		} else {
			false
		}
	}

	/// Adds `property`, and returns whether it was not among them.
	@discardableResult
	mutating func insert(_ property: Property) -> Bool {
		comparedCount += 1
		guard let first = firstByLabel[property.label] else {
			firstByLabel[property.label] = property
			return true
		}
		guard first != property else { return false }
		let further = furtherByLabel[property.label, default: []]
		comparedCount += further.count
		guard !further.contains(property) else { return false }
		furtherByLabel[property.label] = further + [property]
		return true
	}

	/// How many properties those given to `insert(_:)` were compared with, one for each that is the first of its label.
	private(set) var comparedCount = 0

	private var firstByLabel = [String: Property]()
	private var furtherByLabel = [String: [Property]]()
}
