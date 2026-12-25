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

/// What a slot of one function's text names, said of the function's own body, so that the text is the same in every world
/// that lays out the body: the function's own name, or the function a statement of its body calls.
enum FunctionSlotRole: Hashable, Sendable {
	case ownName
	case calleeName(statement: Int)
}

/// One function's text with its names as slots numbered within the text (`NameSlots`), and what each slot names.
struct PrelaidFunctionText: Sendable {
	let text: String
	let roles: [FunctionSlotRole]

}

/// What a row's function text is laid out from: the row, whether the function is `@Sendable`, and what its text depends on
/// beyond them (the labels it takes and their types, then each statement's callee's).
struct RowTextKey: Hashable, Sendable {
	let row: Int32
	let isSendable: Bool
	let parameters: [String]
}

/// A function a layout does not spell, since another layout spells its row's text: the text's key, and this layout's
/// name for each role a slot of the text can name.
struct RowReference: Sendable {
	let key: RowTextKey
	let ownName: String?
	/// The name of the function each statement of the function's body calls, by statement, `nil` for one that calls none.
	let calleeNames: [String?]
	/// Whether the function is of a row beneath a row the world reads as a leaf, which only the rows' functions call.
	var isLeafDescendant = false
}

/// A label a row's function reads from above: whether the function takes it as a parameter, and the type of the
/// declaration it takes or captures, `nil` where nothing answers it.
struct RowRead: Hashable, Sendable {
	let label: String
	let isPassed: Bool
	let type: TypeDescription?
}
