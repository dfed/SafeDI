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
		// Most statements hold no slot and are kept as they are; the bytes between slots are copied a run at a time.
		var text = text
		let replaced = text.withUTF8 { bytes -> String? in
			var output = [UInt8]()
			var runStart = 0
			var position = 0
			while let found = bytes[position...].firstIndex(of: opening[0]) {
				guard bytes[found...].starts(with: opening) else { position = found + 1; continue }
				if output.isEmpty {
					output.reserveCapacity(bytes.count)
				}
				output.append(contentsOf: bytes[runStart..<found])
				position = found + opening.count
				var index = 0
				while bytes[position] != closing[0] {
					index = index * 10 + Int(bytes[position] - UInt8(ascii: "0"))
					position += 1
				}
				position += closing.count
				output.append(contentsOf: replacement(index).utf8)
				runStart = position
			}
			guard runStart > 0 else { return nil }
			output.append(contentsOf: bytes[runStart...])
			return String(decoding: output, as: UTF8.self)
		}
		return replaced ?? text
	}

	/// The marker of the function a layout does not spell, which `replacingRowReferences(in:references:texts:)` replaces
	/// with the text another layout spelled: reference `index` of the layout's references.
	static func rowReference(_ index: Int) -> String {
		"\u{E002}\(mark)\(index)\u{E003}"
	}

	/// `text` with each row reference replaced by the text `texts` holds for it, each slot taking the name the reference
	/// gives its role, and each line after the first indented as the reference's line is; `nil` where `texts` holds no text
	/// of a reference's key, or the text holds a role the reference names nothing for.
	static func replacingRowReferences(in text: String, references: [RowReference], texts: [RowTextKey: PrelaidFunctionText]) -> String? {
		let bytes = Array(text.utf8)
		var output = [UInt8]()
		output.reserveCapacity(bytes.count)
		var position = 0
		var lineStart = 0
		while position < bytes.count {
			guard bytes[position] == referenceOpening[0], bytes[position...].starts(with: referenceOpening) else {
				if bytes[position] == UInt8(ascii: "\n") {
					lineStart = output.count + 1
				}
				output.append(bytes[position])
				position += 1
				continue
			}
			position += referenceOpening.count
			var index = 0
			while bytes[position] != referenceClosing[0] {
				index = index * 10 + Int(bytes[position] - UInt8(ascii: "0"))
				position += 1
			}
			position += referenceClosing.count
			let reference = references[index]
			guard let prelaid = texts[reference.key] else { return nil }
			var names = [String]()
			for role in prelaid.roles {
				let name: String? = switch role {
				case .ownName:
					reference.ownName
				case let .calleeName(statement):
					reference.calleeNames.indices.contains(statement) ? reference.calleeNames[statement] : nil
				case let .boundLocal(statement, parameter):
					reference.boundLocals[statement]?[parameter]
				}
				guard let name else { return nil }
				names.append(name)
			}
			// A copy, not a slice of `output`: a slice keeps `output`'s buffer shared, so each append below would copy the whole
			// output written so far.
			let indentation = Array(output[lineStart...].prefix { $0 == UInt8(ascii: " ") || $0 == UInt8(ascii: "\t") })
			let replaced = Array(replacingSlots(in: prelaid.text, with: names).utf8)
			for byte in replaced {
				output.append(byte)
				if byte == UInt8(ascii: "\n") {
					lineStart = output.count
					output.append(contentsOf: indentation)
				}
			}
		}
		return String(decoding: output, as: UTF8.self)
	}

	/// The run's mark, which every slot holds after its opening character.
	private static let mark = String(UInt64.random(in: 0...UInt64.max), radix: 36) + "."
	private static let opening = Array("\u{E000}\(mark)".utf8)
	private static let closing = Array("\u{E001}".utf8)
	private static let referenceOpening = Array("\u{E002}\(mark)".utf8)
	private static let referenceClosing = Array("\u{E003}".utf8)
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

	/// The text as a layout writes it into an indented body, which leaves out every empty line: its lines that are not
	/// empty, each but the last followed by a line feed.
	var withoutEmptyLines: PrelaidFunctionText {
		// The text's bytes, a line feed kept only after a line that is not empty, and none after the last line.
		var bytes = [UInt8]()
		bytes.reserveCapacity(text.utf8.count)
		var isAtLineStart = true
		for byte in text.utf8 {
			if byte == UInt8(ascii: "\n") {
				if !isAtLineStart {
					bytes.append(byte)
				}
				isAtLineStart = true
			} else {
				bytes.append(byte)
				isAtLineStart = false
			}
		}
		if bytes.last == UInt8(ascii: "\n") {
			bytes.removeLast()
		}
		return PrelaidFunctionText(text: String(decoding: bytes, as: UTF8.self), roles: roles)
	}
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
	/// The local each statement binds a passed argument to, by statement and the parameter's name.
	let boundLocals: [Int: [String: String]]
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
