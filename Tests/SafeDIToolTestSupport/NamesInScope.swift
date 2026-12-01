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

/// The names each function of generated code reads that it neither declares, nor takes, nor sees in a function or
/// initializer that encloses it: what Swift reports as "cannot find … in scope". An approved difference that compares
/// functions with their arguments erased (`FlattenedFunctionText`) cannot see a function that stops taking a parameter
/// it still reads; this check can.
///
/// It reads the text SafeDI generates, not Swift in general: a function or initializer opens on one line that ends with
/// `{` and closes on a line of its indentation holding `}`; a name is declared by `let`, `var`, `func`, a parameter, or a
/// closure's parameters before `in` on one line. Every name a function declares anywhere in its own body counts as seen
/// from all of that body and from each function it encloses, so the check never refuses what Swift accepts for a reason
/// of order. A name read after `.`, before `:`, or in a comment, a string or a compiler directive is not a read.
enum NamesInScope {
	/// The names `text`'s functions read out of scope, each once, in the order they are first read.
	static func namesReadOutOfScope(in text: String) -> [String] {
		let lines = text.components(separatedBy: "\n").map(withoutCommentsAndStrings)
		let functions = lines.indices.compactMap { index -> (parameters: Set<String>, body: Range<Int>)? in
			guard let parameters = parametersOfFunction(declaredOn: lines[index]) else { return nil }
			let indentation = String(lines[index].prefix { $0 == " " })
			let end = lines[(index + 1)...].firstIndex(of: indentation + "}") ?? lines.endIndex
			return (parameters, (index + 1)..<end)
		}
		// The functions whose bodies hold each line, outermost first, and the line's own function, innermost.
		func enclosingFunctions(of line: Int) -> [Int] {
			functions.indices.filter { functions[$0].body.contains(line) }
		}
		var declaredByFunction = functions.map(\.parameters)
		var declaredOutsideEveryFunction = Set<String>()
		for line in lines.indices {
			let declared = namesDeclared(on: lines[line])
			if let innermost = enclosingFunctions(of: line).last {
				declaredByFunction[innermost].formUnion(declared)
			} else {
				declaredOutsideEveryFunction.formUnion(declared)
			}
		}
		var outOfScope = [String]()
		for line in lines.indices where !lines[line].drop(while: { $0 == " " }).hasPrefix("#") {
			let visible = enclosingFunctions(of: line).reduce(declaredOutsideEveryFunction) { $0.union(declaredByFunction[$1]) }
			for name in namesRead(on: lines[line]) where !visible.contains(name) && !outOfScope.contains(name) {
				outOfScope.append(name)
			}
		}
		return outOfScope
	}

	// MARK: Reading a line

	private static let keywords: Set<String> = [
		"_", "any", "as", "async", "await", "break", "case", "catch", "class", "continue", "convenience", "default", "defer", "do",
		"else", "enum", "escaping", "extension", "false", "fileprivate", "final", "for", "func", "guard", "if", "in", "init", "inout",
		"internal", "is", "let", "never", "nil", "nonisolated", "package", "private", "public", "repeat", "required", "rethrows",
		"return", "self", "some", "static", "struct", "super", "switch", "throw", "throws", "true", "try", "var", "where", "while",
	]

	/// `line` with a trailing `//` comment taken out and the contents of each string literal emptied.
	private static func withoutCommentsAndStrings(_ line: String) -> String {
		var result = ""
		var isInString = false
		var previous: Character?
		for character in line {
			if isInString {
				if character == "\"", previous != "\\" {
					isInString = false
					result.append(character)
				}
			} else if character == "\"" {
				isInString = true
				result.append(character)
			} else if character == "/", previous == "/" {
				result.removeLast()
				break
			} else {
				result.append(character)
			}
			previous = character
		}
		return result
	}

	/// The identifiers `line` holds, each with the characters before and after it.
	private static func identifiers(in line: String) -> [(name: String, before: Character?, after: Substring)] {
		var result = [(name: String, before: Character?, after: Substring)]()
		var index = line.startIndex
		while index < line.endIndex {
			let character = line[index]
			guard character.isLetter || character == "_" else {
				index = line.index(after: index)
				continue
			}
			let end = line[index...].firstIndex { !($0.isLetter || $0.isNumber || $0 == "_") } ?? line.endIndex
			let before = index == line.startIndex ? nil : line[line.index(before: index)]
			result.append((String(line[index..<end]), before, line[end...]))
			index = end
		}
		return result
	}

	/// The names `line` reads: identifiers that start in lowercase or with `_`, are no keyword, and are neither a member
	/// (after `.`), an attribute or directive (after `@` or `#`), a label or declared name (before `:`), a declared name,
	/// nor a type SafeDI names (`__safeDI_` and a capital, or `_Values` last). A declaration of a function or initializer
	/// reads nothing in its parameter list, and a declaration of a type reads nothing.
	private static func namesRead(on line: String) -> [String] {
		guard !isTypeDeclaration(line) else { return [] }
		let declared = namesDeclared(on: line)
		let functionName = FlattenedFunctionText.declaredName(in: line)
		let read = parameterList(ofFunctionDeclaredOn: line).map { line.replacingCharacters(in: $0, with: "()") } ?? line
		return identifiers(in: read).compactMap { identifier in
			guard let first = identifier.name.first, first.isLowercase || first == "_",
			      !isTypeSafeDINames(identifier.name),
			      !keywords.contains(identifier.name),
			      !declared.contains(identifier.name), identifier.name != functionName,
			      ![".", "@", "#"].contains(identifier.before),
			      !identifier.after.drop(while: { $0 == " " }).hasPrefix(":") || identifier.after.drop(while: { $0 == " " }).hasPrefix("::")
			else { return nil }
			return identifier.name
		}
	}

	/// The names `line` declares: after `let` or `var`, the name of a function it declares, and a closure's parameters
	/// before `in`.
	private static func namesDeclared(on line: String) -> Set<String> {
		var declared = Set<String>()
		let tokens = identifiers(in: line)
		for (index, token) in tokens.enumerated() where ["let", "var"].contains(token.name) && index + 1 < tokens.count {
			declared.insert(tokens[index + 1].name)
		}
		if let functionName = FlattenedFunctionText.declaredName(in: line) {
			declared.insert(functionName)
		}
		var searchStart = line.startIndex
		while let open = line[searchStart...].firstIndex(of: "{") {
			let afterOpen = line[line.index(after: open)...] + " "
			if let inRange = afterOpen.range(of: " in "), afterOpen[..<inRange.lowerBound].allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" || $0 == "," || $0 == " " }) {
				for name in afterOpen[..<inRange.lowerBound].split(separator: ",") {
					declared.insert(name.trimmingCharacters(in: .whitespaces))
				}
			}
			searchStart = line.index(after: open)
		}
		return declared
	}

	/// Whether `line` declares a type, an extension or a type's member that is no function.
	private static func isTypeDeclaration(_ line: String) -> Bool {
		identifiers(in: line).contains { ["struct", "enum", "class", "extension"].contains($0.name) } && line.hasSuffix("{")
	}

	private static func isTypeSafeDINames(_ name: String) -> Bool {
		(name.hasPrefix("__safeDI_") && name.dropFirst("__safeDI_".count).first?.isUppercase == true) || name.hasSuffix("_Values")
	}

	/// The range of the parameter list, parentheses included, of the function or initializer `line` opens, or `nil`.
	private static func parameterList(ofFunctionDeclaredOn line: String) -> Range<String.Index>? {
		guard parametersOfFunction(declaredOn: line) != nil else { return nil }
		let opener: Range<String.Index>? = if let name = FlattenedFunctionText.declaredName(in: line) {
			line.range(of: "func " + name + "(")
		} else {
			line.range(of: "init(")
		}
		guard let opener else { return nil }
		let open = line.index(before: opener.upperBound)
		var depth = 0
		var previous: Character?
		for index in line[open...].indices {
			let character = line[index]
			defer { previous = character }
			if previous == "-", character == ">" {
				continue
			} else if "([<".contains(character) {
				depth += 1
			} else if ")]>".contains(character) {
				depth -= 1
				if depth == 0 {
					return open..<line.index(after: index)
				}
			}
		}
		return nil
	}

	/// The names of the parameters of the function or initializer `line` opens, or `nil` where it opens neither.
	private static func parametersOfFunction(declaredOn line: String) -> Set<String>? {
		guard line.hasSuffix("{") else { return nil }
		let opener: Range<String.Index>? = if let name = FlattenedFunctionText.declaredName(in: line) {
			line.range(of: "func " + name + "(")
		} else if let declaration = line.range(of: #"^ *((public|internal|package|private|fileprivate|nonisolated|convenience|required|override|@[A-Za-z]+(\([a-z]*\))?) +)*init\("#, options: .regularExpression) {
			line.range(of: "init(", range: declaration)
		} else {
			nil
		}
		guard let opener else { return nil }
		let open = line.index(before: opener.upperBound)
		var depth = 0
		var parameter = ""
		var parameters = [String]()
		var previous: Character?
		for character in line[open...] {
			defer { previous = character }
			if previous == "-", character == ">" {
				// The arrow of a function type is no bracket.
			} else if "([<".contains(character) {
				depth += 1
				if depth == 1 {
					continue
				}
			} else if ")]>".contains(character) {
				depth -= 1
				if depth == 0 {
					parameters.append(parameter)
					break
				}
			} else if character == ",", depth == 1 {
				parameters.append(parameter)
				parameter = ""
				continue
			}
			parameter.append(character)
		}
		return Set(parameters.compactMap { parameter in
			guard let colon = parameter.firstIndex(of: ":") else { return nil }
			return parameter[..<colon].split(separator: " ").last.map(String.init)
		})
	}
}
