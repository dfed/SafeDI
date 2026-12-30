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

/// The rows that answers of a module’s bodies take their values from, which `TypeBodies` follows for the module and
/// `RootReads` for one root.
extension [TypeBody] {
	/// The body and its row that `answer`, in the body of index `index`, takes its value from, or `nil` where it takes it from
	/// no row.
	func row(answering answer: TypeBody.Answer, in index: Int) -> RowOfBody? {
		switch answer {
		case let .row(row):
			RowOfBody(body: index, row: Int(row))
		case let .handed(call, row):
			RowOfBody(body: Int(self[Int(self[index].calls[Int(call)].body)].placeBuilder), row: Int(row))
		case let .item(item):
			if case let .keptByLoop(read, _) = self[index].items[Int(item)].kind {
				row(answering: self[index].reads[Int(read)].answer, in: index)
			} else {
				nil
			}
		case .made, .forwarded, .field, .level, .nothing, .notBoundYet:
			nil
		}
	}

	/// Calls `visit` with each row that `answer`, in the body of index `index`, takes a value from: `row(answering:in:)`, and of
	/// a level each row that the level or one of its fields takes its value from.
	func forEachRow(takenBy answer: TypeBody.Answer, in index: Int, _ visit: (RowOfBody) -> Void) {
		if case let .level(use) = answer {
			let use = self[index].levelUses[Int(use)]
			forEachRow(takenBy: use.answer, in: index, visit)
			for field in use.fields {
				forEachRow(takenBy: self[index].reads[Int(field)].answer, in: index, visit)
			}
		} else if let row = row(answering: answer, in: index) {
			visit(row)
		}
	}

	/// Calls `visit` with each answer that a `@Sendable` function or closure of the body of index `index` captures and no call
	/// hands on: what it reads itself, and the levels that its `Sendable` builders hold.
	func forEachAnswerCapturedOutsideCalls(in index: Int, _ visit: (TypeBody.Answer) -> Void) {
		for read in self[index].reads where read.isInSendableClosure || self[index].isMadeInSendableFunction(Int(read.spot)) {
			visit(read.answer)
		}
		for item in self[index].items where item.property.propertyType.isSendable {
			if case let .place(use) = item.kind {
				visit(.level(use))
			}
		}
	}
}
