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
@testable import SafeDIToolTestSupport

/// What the comparison of a stored value with a computed one (`StoredPlaceGraphChecks`) must not miss where it reads the way to
/// a place, or a member of a set or a dictionary, without `Mirror`.
struct SafeDIToolStoredPathChecksTests {
	private struct Way {
		let path: [Property]
	}

	private static let screenBuilder = Property(label: "screenBuilder", typeDescription: .simple(name: "Instantiator", generics: [.simple(name: "Screen")]))

	@Test
	func firstDifference_isNil_whenWaysHoldTheSameProperties() {
		let path = [Self.screenBuilder, Property(label: "place", typeDescription: .any(.simple(name: "Place"))), Property(label: "note", typeDescription: .optional(.simple(name: "Note")))]
		#expect(StoredPlaceGraphChecks.firstDifference(between: Way(path: path), and: Way(path: path), at: "way") == nil)
	}

	@Test
	func firstDifference_namesProperty_whenLastPropertyOfWayHasAnotherLabel() {
		let read = Way(path: [Self.screenBuilder, Property(label: "place", typeDescription: .simple(name: "Place"))])
		let computed = Way(path: [Self.screenBuilder, Property(label: "window", typeDescription: .simple(name: "Place"))])
		#expect(StoredPlaceGraphChecks.firstDifference(between: read, and: computed, at: "way") == "way.path.1.label is read as `place`, and was computed as `window`")
	}

	@Test
	func firstDifference_namesProperty_whenTypeInWayHasAnotherGeneric() {
		let read = Way(path: [Self.screenBuilder])
		let computed = Way(path: [Property(label: "screenBuilder", typeDescription: .simple(name: "Instantiator", generics: [.simple(name: "Panel")]))])
		#expect(StoredPlaceGraphChecks.firstDifference(between: read, and: computed, at: "way")?.hasPrefix("way.path.0.typeDescription.simple") == true)
	}

	@Test
	func firstDifference_isFound_whenTypesInWayAreEqualAndSpelledApart() {
		// `==` takes `any Place` and `Place` for one type, and the file has to keep which of them the module declares.
		let read = Way(path: [Property(label: "place", typeDescription: .simple(name: "Place"))])
		let computed = Way(path: [Property(label: "place", typeDescription: .any(.simple(name: "Place")))])
		#expect(read.path == computed.path)
		#expect(StoredPlaceGraphChecks.firstDifference(between: read, and: computed, at: "way") != nil)
	}

	@Test
	func firstDifference_isFound_whenMembersOfSetAreEqualAndSpelledApart() {
		let read: Set<TypeDescription> = [.simple(name: "Lamp"), .simple(name: "Place")]
		let computed: Set<TypeDescription> = [.any(.simple(name: "Place")), .simple(name: "Lamp")]
		#expect(read == computed)
		#expect(StoredPlaceGraphChecks.firstDifference(between: read, and: computed, at: "types") != nil)
	}

	@Test
	func firstDifference_isFound_whenKeysOfDictionaryAreEqualAndSpelledApart() {
		let read: [TypeDescription: Int] = [.simple(name: "Lamp"): 1, .simple(name: "Place"): 2]
		let computed: [TypeDescription: Int] = [.any(.simple(name: "Place")): 2, .simple(name: "Lamp"): 1]
		#expect(read == computed)
		#expect(StoredPlaceGraphChecks.firstDifference(between: read, and: computed, at: "types") != nil)
	}

	@Test
	func firstDifference_isFound_whenDictionaryHoldsAnotherValue() {
		#expect(StoredPlaceGraphChecks.firstDifference(between: ["lamp": 1, "place": 2], and: ["lamp": 1, "place": 3], at: "counts") != nil)
	}

	@Test
	func firstDifference_isNil_whenDictionariesHoldTheSame() {
		let labels = (0..<20).map { "label\($0)" }
		let read = Dictionary(uniqueKeysWithValues: labels.map { ($0, [$0]) })
		let computed = Dictionary(uniqueKeysWithValues: labels.reversed().map { ($0, [$0]) })
		#expect(StoredPlaceGraphChecks.firstDifference(between: read, and: computed, at: "labels") == nil)
	}
}
