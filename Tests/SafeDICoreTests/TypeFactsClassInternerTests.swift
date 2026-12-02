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
		#expect(interner.values.array == ["session"])
		#expect(interner.existingID(ofClass: 7) == byValue)
	}

	@Test
	func id_givesNewID_whenWorldMeetsAnotherValueByClassAfterAValueByValue() {
		var interner = TypeFactsClassInterner<String>()
		var hashed = 0
		let byValue = interner.id(ofValue: "session", hashed: &hashed)
		let byClass = interner.id(ofClass: 7, global: 3, hashed: &hashed) { "token" }
		#expect(byClass != byValue)
		#expect(interner.values.array == ["session", "token"])
	}

	@Test
	func existingID_findsValueMetByValueAndRemembersItsClass_whenWorldAsksByClass() {
		var interner = TypeFactsClassInterner<String>()
		var hashed = 0
		let byValue = interner.id(ofValue: "session", hashed: &hashed)
		#expect(interner.existingID(ofClass: 7) == nil)
		#expect(interner.existingID(ofClass: 7, hashed: &hashed) { "session" } == byValue)
		#expect(interner.existingID(ofClass: 7) == byValue)
		#expect(interner.values.array == ["session"])
	}

	@Test
	func existingID_findsNone_whenWorldMetNoValueOfTheClass() {
		var interner = TypeFactsClassInterner<String>()
		var hashed = 0
		#expect(interner.existingID(ofClass: 7, hashed: &hashed) { "session" } == nil)
		_ = interner.id(ofValue: "session", hashed: &hashed)
		#expect(interner.existingID(ofClass: 8, hashed: &hashed) { "token" } == nil)
		#expect(interner.existingID(ofClass: 8) == nil)
		#expect(interner.values.array == ["session"])
	}

	@Test
	func id_givesBaseIDsAndNumbersOnlyWhatBaseLacksAfterIt_whenInternerCopiesFrozenBase() {
		var module = TypeFactsClassInterner<String>()
		var hashed = 0
		let session = module.id(ofClass: 7, global: 3, hashed: &hashed) { "session" }
		let token = module.id(ofValue: "token", hashed: &hashed)
		let frozen = module.frozen()
		var first = frozen
		var second = frozen
		#expect(first.id(ofClass: 7, global: 3, hashed: &hashed) { "session" } == session)
		#expect(first.id(ofValue: "session", hashed: &hashed) == session)
		#expect(first.id(ofClass: 9, global: 5, hashed: &hashed) { "token" } == token)
		let firstOwn = first.id(ofValue: "clock", hashed: &hashed)
		let secondOwn = second.id(ofClass: 11, global: 6, hashed: &hashed) { "queue" }
		#expect(firstOwn == 2)
		#expect(secondOwn == 2)
		#expect(first.values.array == ["session", "token", "clock"])
		#expect(second.values.array == ["session", "token", "queue"])
		#expect(frozen.values.array == ["session", "token"])
	}
}
