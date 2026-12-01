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

import SwiftParser
import SwiftSyntax
import Testing
@testable import SafeDICore

/// A world's interner of one kind of value gives a value one ID however it meets it: by the class the generator's interner
/// gives it, or by the value itself, for a value no record holds an ID of.
struct TypeFactsClassInternerTests {
	@Test
	func id_givesValueMetByValueItsIDAgain_whenWorldThenMeetsValueByClass() {
		var interner = TypeFactsClassInterner<String>()
		var hashed = 0
		let byValue = interner.id(ofValue: "session", hashed: &hashed)
		let byClass = interner.id(ofClass: 7, global: 3, hashed: &hashed) { "session" }
		#expect(byClass == byValue)
		#expect(interner.values == ["session"])
		#expect(interner.existingID(ofClass: 7) == byValue)
	}

	@Test
	func id_givesNewID_whenWorldMeetsAnotherValueByClassAfterAValueByValue() {
		var interner = TypeFactsClassInterner<String>()
		var hashed = 0
		let byValue = interner.id(ofValue: "session", hashed: &hashed)
		let byClass = interner.id(ofClass: 7, global: 3, hashed: &hashed) { "token" }
		#expect(byClass != byValue)
		#expect(interner.values == ["session", "token"])
		#expect(interner.globalIDs == [-1, 3])
	}

	@Test
	func id_givesEachValueItsIDAgain_whenLookupByValueWasReleased() {
		var interner = TypeFactsClassInterner<String>()
		var hashed = 0
		let session = interner.id(ofValue: "session", hashed: &hashed)
		let token = interner.id(ofClass: 7, global: 3, hashed: &hashed) { "token" }
		interner.releaseLookupByValue()
		#expect(interner.existingID(ofValue: "token", hashed: &hashed) == token)
		#expect(interner.id(ofValue: "session", hashed: &hashed) == session)
		#expect(interner.id(ofValue: "user", hashed: &hashed) == 2)
		#expect(interner.values == ["session", "token", "user"])
	}
}
