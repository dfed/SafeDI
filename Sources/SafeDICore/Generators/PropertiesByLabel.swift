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

/// Properties, each once. A label mostly has one of them, which one look at the label tells without a table of its own; those of a
/// label that many types declare are told apart by the hash that each property holds of itself.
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
		lookCount += 1
		guard let first = firstByLabel[property.label] else {
			firstByLabel[property.label] = property
			return true
		}
		guard first != property else { return false }
		return furtherByLabel[property.label, default: []].insert(property).inserted
	}

	/// How many were given to `insert(_:)`, which looks each up once, whatever number of others its label has.
	private(set) var lookCount = 0

	private var firstByLabel = [String: Property]()
	private var furtherByLabel = [String: Set<Property>]()
}
