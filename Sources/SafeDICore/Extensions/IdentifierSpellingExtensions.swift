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

import Foundation
import SwiftParser
import SwiftSyntax

extension String {
	/// This name as generated code spells it where it declares or refers to a value: without the backticks it
	/// was written with, then in backticks only where Swift requires them there – a keyword such as `default`
	/// or `self`, or a raw identifier such as `my leaf`. SafeDI reads every name a declaration gives into this
	/// spelling, so `` `thing` `` and `thing` name one property, and `default` and `` `default` `` another.
	var spelledAsIdentifier: String {
		let name = spelledWithoutBackticks
		return if name.isValidVariableName {
			name
		} else {
			"`\(name)`"
		}
	}

	/// Whether Swift takes this name as a variable’s name without backticks, as `isValidSwiftIdentifier(for: .variableName)`
	/// decides. That check parses a declaration, which costs more than SafeDI’s reading of the declaration the name is in,
	/// so a word of ASCII letters, digits, and underscores that begins with a letter, or with an underscore and holds more,
	/// is decided by whether it is a keyword the lexer reserves: Swift lexes every other such word as an identifier.
	var isValidVariableName: Bool {
		guard isPlainASCIIWord else {
			return isValidSwiftIdentifier(for: .variableName)
		}
		return !keywordsVariableNamesCannotSpell.contains(self)
	}

	/// Whether this text is a word of ASCII letters, digits, and underscores that begins with a letter, or with an
	/// underscore and holds more: a lone underscore is the wildcard, never a name.
	private var isPlainASCIIWord: Bool {
		var bytes = utf8.makeIterator()
		guard let firstByte = bytes.next(),
		      firstByte.isASCIILetter || (firstByte == UInt8(ascii: "_") && utf8.count > 1)
		else {
			return false
		}
		while let byte = bytes.next() {
			guard byte.isASCIILetter || byte == UInt8(ascii: "_") || (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte) else {
				return false
			}
		}
		return true
	}

	/// This name without the backticks it was written with, as prose names it: `` `inout` `` is `inout`.
	public var spelledWithoutBackticks: String {
		// Most names hold no backtick, and scanning their bytes is far cheaper than rebuilding them by character. The bytes are
		// scanned in place: read one by one through `utf8`, they cost several times as much.
		var name = self
		let holdsBacktick = name.withUTF8 { $0.contains(UInt8(ascii: "`")) }
		return holdsBacktick ? String(filter { $0 != "`" }) : self
	}

	/// The identifier that this text, which joins names in `spelledAsIdentifier` spelling with text such as
	/// `__safeDI_` or `_lazilyInstantiated`, spells: `__safeDI_` + `` `default` `` is `__safeDI_default`, and
	/// `__safeDI_` + `` `my leaf` `` is `` `__safeDI_my leaf` ``. Joining names that need no backticks with
	/// such text makes a name that needs none, so only text holding a backtick is spelled again.
	var spelledAsJoinedIdentifier: String {
		// A byte search: emission joins a name for every builder function, and `contains(_:)` of a `String` searches
		// through Foundation.
		utf8.contains(UInt8(ascii: "`")) ? spelledAsIdentifier : self
	}

	/// This code cut into names and what stands between them. A name in backticks is one name, whatever it holds.
	/// It reads each character once.
	var namesAndWhatIsBetween: [(text: String, isName: Bool)] {
		var pieces = [(text: String, isName: Bool)]()
		var isInBackticks = false
		for character in self {
			let isBacktick = character == "`"
			let isName = isInBackticks || isBacktick || character.isLetter || character.isNumber || character == "_" || character == "$"
			if isBacktick {
				isInBackticks.toggle()
			}
			if pieces.last?.isName == isName {
				pieces[pieces.count - 1].text.append(character)
			} else {
				pieces.append((text: String(character), isName: isName))
			}
		}
		return pieces
	}

	/// The name that this code, which reads a value or a member of it, starts with, as code spells it. A name in backticks may
	/// hold dots and spaces.
	var nameAtStartOfAccess: Substring {
		guard hasPrefix("`"), let closing = dropFirst().firstIndex(of: "`") else { return prefix { $0 != "." && $0 != " " } }
		return self[...closing]
	}

	/// This name, in `spelledAsIdentifier` spelling, as a call spells it as an argument label. Swift takes every
	/// keyword but `inout` as an argument label without backticks, and warns where a call escapes one, so only
	/// `inout`, `_`, and raw identifiers keep their backticks. A name of letters alone needs backticks only
	/// when it is a keyword.
	var spelledAsArgumentLabel: String {
		guard first == "`" else { return self }
		let name = dropFirst().dropLast()
		return if name != "inout", name.allSatisfy({ $0.isASCII && $0.isLetter }) {
			String(name)
		} else {
			self
		}
	}
}

extension String {
	/// This name, in `spelledAsIdentifier` spelling, as a type's member declaration spells it: `Type` and `Protocol` in
	/// backticks too, which Swift rejects as a member's name written bare, since `foo.Type` and `foo.Protocol` are
	/// metatypes.
	var spelledAsMemberDeclarationName: String {
		switch spelledWithoutBackticks {
		case "Type", "Protocol":
			"`\(spelledWithoutBackticks)`"
		default:
			self
		}
	}

	/// The name under which an initializer that assigns the member of this name, in `spelledAsIdentifier` spelling, reads
	/// the parameter that sets it: this name, or, for `self`, `ReservedName.selfParameterName`, since a parameter named
	/// `self` hides the instance whose members the initializer assigns.
	var spelledAsAssigningParameterName: String {
		spelledWithoutBackticks == "self" ? ReservedName.selfParameterName : self
	}

	/// The declaration of the parameter of an initializer that assigns the member of this name, in `spelledAsIdentifier`
	/// spelling, from it: `label`, the parameter's argument label as the initializer spells it, which names the parameter
	/// too, or, where the parameter is read by another name (`spelledAsAssigningParameterName`), `label` followed by it.
	func spelledAsAssigningParameter(labeled label: String) -> String {
		let name = spelledAsAssigningParameterName
		return name == self ? label : "\(label.spelledAsArgumentLabel) \(name)"
	}

	/// This name, in `spelledAsIdentifier` spelling, as an expression spells it after a `.` to read a member: as an
	/// argument label, except `init` and `self`, which keep their backticks, since `foo.init` and `foo.self` are an
	/// initializer and the value itself.
	var spelledAsMemberReference: String {
		switch spelledWithoutBackticks {
		case "init", "self":
			self
		default:
			spelledAsArgumentLabel
		}
	}
}

extension TokenSyntax {
	/// The name this token gives a parameter, in `spelledAsIdentifier` spelling, or `_` for a wildcard.
	var spelledAsParameterName: String {
		tokenKind == .wildcard ? text : text.spelledAsIdentifier
	}
}

/// The keywords Swift does not take as a variable’s name without backticks, which the lexer reserves
/// (`IdentifierSpellingTests` checks that these are exactly the keywords `isValidSwiftIdentifier(for: .variableName)`
/// rejects).
let keywordsVariableNamesCannotSpell: Set<String> = [
	"Any", "Self", "as", "associatedtype", "break", "case", "catch", "class", "continue", "default", "defer",
	"deinit", "do", "else", "enum", "extension", "fallthrough", "false", "fileprivate", "for", "func", "guard",
	"if", "import", "in", "init", "inout", "internal", "is", "let", "nil", "operator", "precedencegroup",
	"private", "protocol", "public", "repeat", "rethrows", "return", "self", "static", "struct", "subscript",
	"super", "switch", "throw", "throws", "true", "try", "typealias", "var", "where", "while",
]

extension UInt8 {
	/// Whether this byte is an ASCII letter.
	fileprivate var isASCIILetter: Bool {
		(UInt8(ascii: "a")...UInt8(ascii: "z")).contains(self) || (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains(self)
	}
}
