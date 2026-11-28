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

/// The names a layout claims, spelled as slots that the root's text replaces once it is spelled, so that a function's text
/// holds no name its world's allocator chose: the same function spelled in two worlds is the same text, with each world's
/// names put in its slots.
///
/// A slot is a character of Unicode's private use area, a mark drawn at random once per run, its index among the names
/// claimed in decimal, and a second such character. No Swift identifier holds the private use area, and a literal of the
/// module's would have to hold the run's mark to be read as a slot, so the names never depend on what a literal holds.
enum NameSlots {
	/// The text of slot `index`.
	static func slot(_ index: Int) -> String {
		"\u{E000}\(mark)\(index)\u{E001}"
	}

	/// `text` with each slot replaced by the name at its index of `names`, which holds every slot's: a slot is only ever
	/// spelled by `slot(_:)`, since no literal holds the run's mark.
	static func replacingSlots(in text: String, with names: [String]) -> String {
		replacingSlots(in: text) { names[$0] }
	}

	/// `text` with each slot replaced by `replacement(index)`, its index among the slots of the names `text` was spelled
	/// with.
	static func replacingSlots(in text: String, by replacement: (Int) -> String) -> String {
		let bytes = Array(text.utf8)
		var output = [UInt8]()
		output.reserveCapacity(bytes.count)
		var position = 0
		while position < bytes.count {
			guard bytes[position] == opening[0], bytes[position...].starts(with: opening) else {
				output.append(bytes[position])
				position += 1
				continue
			}
			position += opening.count
			var index = 0
			while bytes[position] != closing[0] {
				index = index * 10 + Int(bytes[position] - UInt8(ascii: "0"))
				position += 1
			}
			position += closing.count
			output.append(contentsOf: replacement(index).utf8)
		}
		return String(decoding: output, as: UTF8.self)
	}

	/// The run's mark, which every slot holds after its opening character.
	private static let mark = String(UInt64.random(in: 0...UInt64.max), radix: 36) + "."
	private static let opening = Array("\u{E000}\(mark)".utf8)
	private static let closing = Array("\u{E001}".utf8)
}

/// What a slot of a layout names: a class's function, or the local a call binds a passed argument to before it calls.
enum SlotRole: Hashable {
	case functionName(ofClass: Int)
	case boundLocal(CallSite, parameter: String)
}

/// What a slot of one function's text names, said of the function's own body, so that the text is the same in every world
/// that lays out the body: the function's own name, the function a statement of its body calls, or the local a statement
/// of its body binds a passed argument to.
enum FunctionSlotRole: Hashable, Sendable {
	case ownName
	case calleeName(statement: Int)
	case boundLocal(statement: Int, parameter: String)
}

/// One function's text with its names as slots numbered within the text (`NameSlots`), and what each slot names.
struct PrelaidFunctionText: Sendable {
	let text: String
	let roles: [FunctionSlotRole]
}
