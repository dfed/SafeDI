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

/// Entry 42, the functions of a cycle's members declared side by side (lead, 2026-11-29). Laid out from the per-type plan,
/// every member of a cycle has its function in the body that declares the cycle's first function, beside it, and takes
/// as a parameter each value it reads that the function it was built inside binds; the tree declares each member's
/// function inside the function of the member that builds it, just before the statement that first refers to it, and
/// captures those values. The rewrite nests a function every reference to which, outside its own declaration, lies in one
/// function beside it, before the first statement of that function's body that refers to it; gives a statement of a
/// nested body that calls a function named for another property a copy of that function named for its own property, as
/// entry 28 does in one body, where the tree's text declares that name; drops a parameter that every call passes under
/// its own label where the nearest function enclosing the nested one that takes that label takes it in the same type,
/// with the argument; and writes an instantiator whose closure only calls a function with no argument as the
/// instantiator of the function. A function is `@Sendable` in the records' text exactly where a `@Sendable` function,
/// or a `Sendable` wrapper, refers to it from outside it (`requiresSendable`), or nothing is rewritten; once nested it
/// keeps the mark only where that still holds.
/// The records' text is at most two lines longer than the tree's for each value a closure passes a member's function
/// (`linesWithinTheTreesAndTwoPerValuePassedByClosure`), or nothing is rewritten: the lead's line rule for the entry, whose
/// other half, a module's total over the graph at most the tree's, a report over the module's roots checks.
enum NestedCycleFunctionRewrite {
	static func rewritten(_ nodeRecordsText: String, treeText: String) -> String? {
		var code = NestedFunctionLines(nodeRecordsText)
		guard code.marksExactlyTheFunctionsThatRequireSendable(),
		      code.linesWithinTheTreesAndTwoPerValuePassedByClosure(treeLineCount: treeText.components(separatedBy: "\n").count)
		else { return nil }
		let treeFunctions = NestedFunctionLines(treeText).functions
		var rewrote = false
		while code.copyNextSharedFunctionIntoNestedBody(treeText: treeText) || code.nestNextFunction(nestedByTreeIn: treeFunctions) || code.dropNextCapturedParameter() || code.collapseNextInstantiatorClosure() {
			rewrote = true
		}
		guard rewrote else { return nil }
		code.markExactlyTheFunctionsThatRequireSendable()
		return code.text
	}
}

/// Generated code as lines, with the builder functions it declares at any depth.
struct NestedFunctionLines {
	init(_ text: String) {
		lines = text.components(separatedBy: "\n")
	}

	var text: String {
		lines.joined(separator: "\n")
	}

	private(set) var lines: [String]

	struct Function {
		let name: String
		/// The line of the declaration and the line of its closing brace.
		let start: Int
		let end: Int
		let indentation: Int
		let isSendable: Bool
		let parameters: [(label: String, type: String)]
		let returnType: String

		func contains(_ index: Int) -> Bool {
			start <= index && index <= end
		}

		/// Whether the function's body holds the line at `index`.
		func encloses(_ index: Int) -> Bool {
			start < index && index < end
		}
	}

	static let sendablePrefix = "@Sendable nonisolated "

	/// Every function the text declares, in the order of their declarations.
	var functions: [Function] {
		var functions = [Function]()
		for (index, line) in lines.enumerated() {
			let indentation = Self.indentation(of: line)
			var declaration = Substring(line).dropFirst(indentation)
			let isSendable = declaration.hasPrefix(Self.sendablePrefix)
			if isSendable {
				declaration = declaration.dropFirst(Self.sendablePrefix.count)
			}
			guard declaration.hasPrefix("func "), declaration.hasSuffix(" {"),
			      let open = declaration.firstIndex(of: "("),
			      let close = Self.matchingParenthesis(in: declaration, openedAt: open),
			      declaration[declaration.index(after: close)...].hasPrefix(" -> "),
			      let end = lines[index...].firstIndex(of: String(repeating: " ", count: indentation) + "}")
			else { continue }
			let parameters = Self.topLevelParts(of: declaration[declaration.index(after: open)..<close]).compactMap { part -> (label: String, type: String)? in
				guard let colon = part.range(of: ": ") else { return nil }
				return (String(part[..<colon.lowerBound]), String(part[colon.upperBound...]))
			}
			functions.append(Function(
				name: String(declaration[declaration.index(declaration.startIndex, offsetBy: "func ".count)..<open]),
				start: index,
				end: end,
				indentation: indentation,
				isSendable: isSendable,
				parameters: parameters,
				returnType: String(declaration[declaration.index(after: close)...].dropFirst(" -> ".count).dropLast(" {".count)),
			))
		}
		return functions
	}

	// MARK: The `@Sendable` mark

	/// Whether every function is marked `@Sendable` exactly where something outside it that is `@Sendable` refers to it.
	func marksExactlyTheFunctionsThatRequireSendable() -> Bool {
		let functions = functions
		return functions.allSatisfy { $0.isSendable == requiresSendable($0, among: functions) }
	}

	/// Marks each function `@Sendable` exactly where something outside it that is `@Sendable` refers to it.
	mutating func markExactlyTheFunctionsThatRequireSendable() {
		let functions = functions
		for function in functions {
			let isRequired = requiresSendable(function, among: functions)
			guard isRequired != function.isSendable else { continue }
			let line = lines[function.start]
			let indentation = String(line.prefix(function.indentation))
			lines[function.start] = isRequired
				? indentation + Self.sendablePrefix + String(line.dropFirst(function.indentation))
				: indentation + String(line.dropFirst(function.indentation + Self.sendablePrefix.count))
		}
	}

	/// Whether a reference to `function` from outside its own declaration is handed to a `Sendable` wrapper, lies in a
	/// `Sendable` wrapper's closure, or lies in a `@Sendable` function that does not enclose `function`, which then captures
	/// it.
	func requiresSendable(_ function: Function, among functions: [Function]) -> Bool {
		for (index, line) in lines.enumerated() where !function.contains(index) && Self.references(function.name, in: line) {
			if Self.handsToSendableWrapper(function.name, in: line) {
				return true
			}
			if functions.contains(where: { $0.isSendable && $0.encloses(index) && !$0.encloses(function.start) }) {
				return true
			}
			let indentation = Self.indentation(of: line)
			if let opening = lines[..<index].lastIndex(where: { Self.indentation(of: $0) < indentation }), Self.opensSendableWrapperClosure(lines[opening]) {
				return true
			}
		}
		return false
	}

	// MARK: The steps

	/// Gives the next statement of a nested body that refers to a function named for another property a copy of it named
	/// for the statement's own property, which the tree's text declares and the records' text does not, declared just
	/// before the statement.
	mutating func copyNextSharedFunctionIntoNestedBody(treeText: String) -> Bool {
		let functions = functions
		for function in functions {
			let ownProperty = function.name.dropFirst("__safeDI_".count)
			for (index, line) in lines.enumerated() where !function.contains(index) {
				let indentation = Self.indentation(of: line)
				guard indentation != function.indentation, let property = Self.boundProperty(of: line, indentation: indentation), property != ownProperty else { continue }
				let end = statementEnd(startingAt: index, indentation: indentation)
				let copyName = "__safeDI_" + property
				guard lines[index..<end].contains(where: { Self.references(function.name, in: $0) }),
				      treeText.contains("func \(copyName)("),
				      !functions.contains(where: { $0.name == copyName })
				else { continue }
				var copy = Self.reindented(Array(lines[function.start...function.end]), by: indentation - function.indentation)
				copy[0] = Self.replacingReferences(to: function.name, with: copyName, in: copy[0])
				for statementIndex in index..<end {
					lines[statementIndex] = Self.replacingReferences(to: function.name, with: copyName, in: lines[statementIndex])
				}
				lines.insert(contentsOf: copy, at: index)
				return true
			}
		}
		return false
	}

	/// Moves the next function every reference to which, outside its own declaration, lies in one function declared beside
	/// it into that function's body, just before the first statement of the body that refers to it, where the tree's text
	/// declares a function of its name inside one of that function's name (`treeFunctions`): a function the tree declares
	/// beside it stays.
	mutating func nestNextFunction(nestedByTreeIn treeFunctions: [Function]) -> Bool {
		let functions = functions
		for function in functions {
			let declaringBody = declaringFunction(of: function, among: functions)
			let references = lines.indices.filter { !function.contains($0) && Self.references(function.name, in: lines[$0]) }
			let hosts = functions.filter { host in
				host.start != function.start && host.indentation == function.indentation
					&& declaringFunction(of: host, among: functions)?.start == declaringBody?.start
					&& references.allSatisfy { host.encloses($0) }
			}
			guard !references.isEmpty, hosts.count == 1, let host = hosts.first,
			      treeFunctions.contains(where: { treeHost in
			      	treeHost.name == host.name && treeFunctions.contains { $0.name == function.name && treeHost.encloses($0.start) }
			      })
			else { continue }
			let bodyIndentation = host.indentation + 4
			guard let target = ((host.start + 1)..<host.end).first(where: { index in
				Self.indentation(of: lines[index]) == bodyIndentation && Self.startsStatement(lines[index])
					&& lines[index..<statementEnd(startingAt: index, indentation: bodyIndentation)].contains { Self.references(function.name, in: $0) }
			}) else { continue }
			let declaration = Self.reindented(Array(lines[function.start...function.end]), by: bodyIndentation - function.indentation)
			lines.removeSubrange(function.start...function.end)
			lines.insert(contentsOf: declaration, at: target > function.start ? target - declaration.count : target)
			return true
		}
		return false
	}

	/// Drops the next parameter of a nested function that every call passes under its own label, `label: label`, where a
	/// function enclosing it takes that label and no body between declares it again, with the argument of each call.
	mutating func dropNextCapturedParameter() -> Bool {
		let functions = functions
		for function in functions {
			let enclosing = functions.filter { $0.encloses(function.start) }
			guard !enclosing.isEmpty else { continue }
			// The nearest enclosing function that takes the label is what the nested function captures in its place, so the
			// parameter is dropped only where that function takes it in the same type.
			for parameter in function.parameters where enclosing.last(where: { enclosingFunction in enclosingFunction.parameters.contains { $0.label == parameter.label } })?.parameters.contains(where: { $0.label == parameter.label && $0.type == parameter.type }) == true {
				let redeclared = lines.indices.contains { index in
					enclosing.contains { $0.encloses(index) } && !function.contains(index) && Self.boundProperty(of: lines[index], indentation: Self.indentation(of: lines[index])) == parameter.label
				}
				let argument = "\(parameter.label): \(parameter.label)"
				let calls = lines.indices.filter { $0 != function.start }.flatMap { index in Self.argumentLists(ofCallsTo: function.name, in: lines[index]).map { (index, $0) } }
				guard !redeclared, !calls.isEmpty, calls.allSatisfy({ $0.1.contains(argument) }) else { continue }
				for index in Set(calls.map(\.0)).sorted() {
					lines[index] = Self.droppingArgument(argument, fromCallsTo: function.name, in: lines[index])
				}
				let remaining = function.parameters.filter { $0.label != parameter.label }.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
				lines[function.start] = String(repeating: " ", count: function.indentation) + (function.isSendable ? Self.sendablePrefix : "") + "func \(function.name)(\(remaining)) -> \(function.returnType) {"
				return true
			}
		}
		return false
	}

	/// Whether the lines number at most `treeLineCount` and two more for each argument of a call that a wrapper's closure
	/// makes alone that is not the wrapper's forwarded value, `$0`: the tree's instantiator of the function the call names
	/// is one line where the closure is three.
	func linesWithinTheTreesAndTwoPerValuePassedByClosure(treeLineCount: Int) -> Bool {
		var valuesPassedByClosure = 0
		for index in lines.indices.dropLast(2) where lines[index].hasSuffix("> {") {
			let indentation = Self.indentation(of: lines[index])
			let call = lines[index + 1].dropFirst(indentation + 4)
			guard call.hasPrefix("__safeDI_"), lines[index + 2] == String(repeating: " ", count: indentation) + "}",
			      let open = call.firstIndex(of: "("), call.hasSuffix(")")
			else { continue }
			valuesPassedByClosure += Self.topLevelParts(of: call[call.index(after: open)..<call.index(before: call.endIndex)]).count { !$0.hasSuffix("$0") }
		}
		return lines.count <= treeLineCount + 2 * valuesPassedByClosure
	}

	/// Writes the next instantiator whose closure only calls a function with no argument as the instantiator of the
	/// function, as the tree writes it: `Instantiator<T>(__safeDI_x)`.
	mutating func collapseNextInstantiatorClosure() -> Bool {
		for index in lines.indices.dropLast(2) {
			let opening = lines[index]
			let indentation = Self.indentation(of: opening)
			let call = lines[index + 1].dropFirst(indentation + 4)
			guard opening.hasSuffix("> {"),
			      Self.isPlainInstantiatorBinding(opening.dropFirst(indentation).dropLast(" {".count)),
			      lines[index + 1].hasPrefix(String(repeating: " ", count: indentation + 4)),
			      call.hasPrefix("__safeDI_"), call.hasSuffix("()"),
			      call.dropLast(2).allSatisfy(Self.isIdentifierCharacter),
			      lines[index + 2] == String(repeating: " ", count: indentation) + "}"
			else { continue }
			lines.replaceSubrange(index...(index + 2), with: [String(opening.dropLast(" {".count)) + "(" + String(call.dropLast(2)) + ")"])
			return true
		}
		return false
	}

	// MARK: Reading the lines

	/// The function whose body declares `function`, or `nil` for one at the top of the text.
	private func declaringFunction(of function: Function, among functions: [Function]) -> Function? {
		functions.filter { $0.encloses(function.start) }.max { $0.start < $1.start }
	}

	/// The line after the statement that starts at `start`, whose first line is at `indentation`.
	private func statementEnd(startingAt start: Int, indentation: Int) -> Int {
		var end = start + 1
		while end < lines.count {
			let lineIndentation = Self.indentation(of: lines[end])
			if lineIndentation > indentation {
				end += 1
			} else if lineIndentation == indentation, lines[end].dropFirst(indentation).first == "}" {
				return end + 1
			} else {
				return end
			}
		}
		return end
	}

	private static func indentation(of line: String) -> Int {
		line.prefix { $0 == " " }.count
	}

	private static func startsStatement(_ line: String) -> Bool {
		line.drop { $0 == " " }.first.map { $0 != "}" } == true
	}

	/// The label a statement's first line binds, `let <label>` or `let <label>: <type>`.
	private static func boundProperty(of line: String, indentation: Int) -> String? {
		let statement = line.dropFirst(indentation)
		guard statement.hasPrefix("let ") else { return nil }
		let label = statement.dropFirst("let ".count).prefix(while: isIdentifierCharacter)
		return label.isEmpty ? nil : String(label)
	}

	/// Whether `binding`, `let x = Instantiator<T>` or `let x = SendableInstantiator<T>`, binds an instantiator the tree
	/// writes around a function.
	private static func isPlainInstantiatorBinding(_ binding: Substring) -> Bool {
		guard binding.hasPrefix("let "), let equals = binding.range(of: " = ") else { return false }
		let wrapper = binding[equals.upperBound...]
		return wrapper.hasPrefix("Instantiator<") || wrapper.hasPrefix("SendableInstantiator<")
	}

	/// Whether `line` hands `name` to a `Sendable` wrapper, `SendableInstantiator<T>(name)` or its erased twin.
	private static func handsToSendableWrapper(_ name: String, in line: String) -> Bool {
		line.contains(">(\(name))") && (line.contains("SendableInstantiator<") || line.contains("SendableErasedInstantiator<"))
	}

	/// Whether `line` opens the closure of a `Sendable` wrapper.
	private static func opensSendableWrapperClosure(_ line: String) -> Bool {
		line.hasSuffix("> {") && (line.contains("SendableInstantiator<") || line.contains("SendableErasedInstantiator<") || line.contains("SendableLazilyInstantiated<"))
	}

	private static func reindented(_ lines: [String], by shift: Int) -> [String] {
		lines.map { shift >= 0 ? String(repeating: " ", count: shift) + $0 : String($0.dropFirst(-shift)) }
	}

	private static func isIdentifierCharacter(_ character: Character) -> Bool {
		character.isLetter || character.isNumber || character == "_"
	}

	private static func referenceRanges(of name: String, in line: String) -> [Range<String.Index>] {
		var ranges = [Range<String.Index>]()
		var searchStart = line.startIndex
		while let range = line.range(of: name, range: searchStart..<line.endIndex) {
			let boundedBefore = range.lowerBound == line.startIndex || !isIdentifierCharacter(line[line.index(before: range.lowerBound)])
			let boundedAfter = range.upperBound == line.endIndex || !isIdentifierCharacter(line[range.upperBound])
			if boundedBefore, boundedAfter {
				ranges.append(range)
			}
			searchStart = range.upperBound
		}
		return ranges
	}

	private static func references(_ name: String, in line: String) -> Bool {
		!referenceRanges(of: name, in: line).isEmpty
	}

	private static func replacingReferences(to name: String, with replacement: String, in line: String) -> String {
		var result = line
		for range in referenceRanges(of: name, in: line).reversed() {
			result.replaceSubrange(range, with: replacement)
		}
		return result
	}

	/// The arguments of each call of `name` in `line`, split at their top-level commas.
	private static func argumentLists(ofCallsTo name: String, in line: String) -> [[String]] {
		referenceRanges(of: name, in: line).compactMap { range in
			guard range.upperBound < line.endIndex, line[range.upperBound] == "(",
			      let close = matchingParenthesis(in: line[...], openedAt: range.upperBound)
			else { return nil }
			return topLevelParts(of: line[line.index(after: range.upperBound)..<close])
		}
	}

	/// `line` with `argument` removed from each call of `name`.
	private static func droppingArgument(_ argument: String, fromCallsTo name: String, in line: String) -> String {
		var result = line
		for range in referenceRanges(of: name, in: line).reversed() {
			guard range.upperBound < result.endIndex, result[range.upperBound] == "(",
			      let close = matchingParenthesis(in: result[...], openedAt: range.upperBound)
			else { continue }
			let arguments = topLevelParts(of: result[result.index(after: range.upperBound)..<close]).filter { $0 != argument }
			result.replaceSubrange(result.index(after: range.upperBound)..<close, with: arguments.joined(separator: ", "))
		}
		return result
	}

	private static func matchingParenthesis(in text: Substring, openedAt open: String.Index) -> String.Index? {
		var depth = 0
		for index in text[open...].indices {
			switch text[index] {
			case "(":
				depth += 1
			case ")":
				depth -= 1
				if depth == 0 {
					return index
				}
			default:
				break
			}
		}
		return nil
	}

	/// `list` split at the commas outside every bracket.
	private static func topLevelParts(of list: Substring) -> [String] {
		var parts = [String]()
		var depth = 0
		var part = ""
		for character in list {
			switch character {
			case "(", "<", "[":
				depth += 1
			case ")", "]":
				depth -= 1
			case ">" where part.hasSuffix("-"):
				break
			case ">":
				depth -= 1
			case "," where depth == 0:
				parts.append(part.trimmingCharacters(in: .whitespaces))
				part = ""
				continue
			default:
				break
			}
			part.append(character)
		}
		if !part.trimmingCharacters(in: .whitespaces).isEmpty {
			parts.append(part.trimmingCharacters(in: .whitespaces))
		}
		return parts
	}
}
