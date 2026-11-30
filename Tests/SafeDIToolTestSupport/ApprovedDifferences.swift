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

/// One approved difference between the code laid out from node records and the code a root's tree spells: an entry of
/// the list of approved byte differences, as a rewrite of the records' text into the text the tree writes for the same
/// root. A rewrite is the entry's own change of structure and nothing else: a root whose rewritten text is not the
/// tree's, byte for byte, still differs (`ApprovedDifferences.normalized(nodeRecordsText:treeText:)`).
struct ApprovedDifference: Sendable {
	/// The entry's number in the list of approved differences.
	let entry: Int
	/// What the entry is, in a few words.
	let name: String
	/// The records' text with the entry's difference written as the tree writes it, or `nil` where the text holds none.
	/// The tree's text is read only to choose among the candidates the records' text itself holds, or, for an entry that
	/// only moves code, to be returned where the two texts are equal once what the entry moves is taken out of both.
	let rewrite: @Sendable (_ nodeRecordsText: String, _ treeText: String) -> String?
}

enum ApprovedDifferences {
	/// Every approved difference the check of node records knows, in the order it applies them.
	static let all: [ApprovedDifference] = [
		ApprovedDifference(entry: 24, name: "one @Sendable set of a cycle's functions both families call", rewrite: SharedCycleFunctionsAcrossFamiliesRewrite.rewritten),
		ApprovedDifference(entry: 58, name: "a function the tree names apart, under its own name", rewrite: OwnNameRewrite.rewritten),
		ApprovedDifference(entry: 13, name: "optional channel, rule A", rewrite: OptionalChannelRewrite.rewritten),
		ApprovedDifference(entry: 24, name: "a filled call’s root laid out by the type key", rewrite: FilledCallFunctionsRewrite.rewritten),
		ApprovedDifference(entry: 28, name: "one function for properties of one type", rewrite: SharedFunctionRewrite.rewritten),
		ApprovedDifference(entry: 52, name: "a rename laid out by type", rewrite: RenameByTypeRewrite.rewritten),
		ApprovedDifference(entry: 55, name: "an inner builder declared apart where the tree shadows it", rewrite: ShadowedBuilderRewrite.rewritten),
		ApprovedDifference(entry: 56, name: "a function reused where the tree nests a fresh copy", rewrite: ReusedFunctionRewrite.rewritten),
		ApprovedDifference(entry: 24, name: "one @Sendable function closes a cycle both families open", rewrite: SharedCycleFunctionRewrite.rewritten),
		ApprovedDifference(entry: 42, name: "the functions of a cycle's members side by side", rewrite: NestedCycleFunctionRewrite.rewritten),
	]

	/// The records' text after each approved difference that it holds is rewritten as the tree writes it, and the entries
	/// rewritten, where the result is the tree's text; `nil` where the texts still differ, or were equal to begin with.
	static func normalized(nodeRecordsText: String, treeText: String, by differences: [ApprovedDifference] = all) -> (text: String, entries: [Int])? {
		guard nodeRecordsText != treeText else { return nil }
		var text = nodeRecordsText
		var entries = [Int]()
		for difference in differences {
			guard let rewritten = difference.rewrite(text, treeText) else { continue }
			text = rewritten
			entries.append(difference.entry)
		}
		guard text == treeText else { return nil }
		return (text, entries)
	}
}

/// Entry 58, a function the tree names apart written under its own name (lead, 2026-11-30; entry 29 retired). Where
/// another body nests a function `__safeDI_<label>`, the tree names a function of that label `__safeDI_<label>_`; the
/// type key writes `__safeDI_<label>` for both and relies on Swift's scopes, where a nested function hides an outer one
/// of its name. The rewrite resolves each reference to the declaration nearest it, as Swift does, and gives a declaration
/// the tree's name where the tree declares a function of that name on the line the declaration spells, and the records'
/// text declares nothing of it: the new name is one no other declaration has, so every reference reads what it read.
enum OwnNameRewrite {
	static func rewritten(_ nodeRecordsText: String, treeText: String) -> String? {
		let declaredNames = Set(nodeRecordsText.components(separatedBy: "\n").compactMap(FlattenedFunctionText.declaredName(in:)))
		let treeLines = Set(treeText.components(separatedBy: "\n"))
		var lines = RenameByTypeRewrite.withEachDeclarationNamedApart(nodeRecordsText).components(separatedBy: "\n")
		var renames = [(declaration: String, name: String)]()
		for line in lines {
			guard let declaration = FlattenedFunctionText.declaredName(in: line), let marker = declaration.range(of: declarationMarker) else { continue }
			let name = String(declaration[..<marker.lowerBound]) + "_"
			guard !declaredNames.contains(name), treeLines.contains(withoutDeclarationMarkers(line.replacingOccurrences(of: declaration + "(", with: name + "("))) else { continue }
			renames.append((declaration, name))
		}
		guard !renames.isEmpty else { return nil }
		for index in lines.indices {
			lines[index] = withoutDeclarationMarkers(renames.reduce(lines[index]) { line, rename in
				line.replacingOccurrences(of: "(?<![A-Za-z0-9_])" + rename.declaration + "(?![A-Za-z0-9_])", with: rename.name, options: .regularExpression)
			})
		}
		return lines.joined(separator: "\n")
	}

	/// What `RenameByTypeRewrite.withEachDeclarationNamedApart` appends to a name, before the declaration's number.
	private static let declarationMarker = "__declaration"

	private static func withoutDeclarationMarkers(_ line: String) -> String {
		line.replacingOccurrences(of: declarationMarker + "[0-9]+(?![A-Za-z0-9_])", with: "", options: .regularExpression)
	}
}

/// Entry 13, the optional channel under rule A. Laid out from the facts, a call that passes `nil` for a read received
/// only if available goes to the function that takes the read in its declared form, `theme: Theme?`, and a function a
/// wrapper answers takes the wrapper itself, `theme: LazilyInstantiated<Theme>`, and reads its instance. The tree gives
/// the `nil` to the function of a place a wrapper answers instead, whose parameter it makes optional,
/// `theme: LazilyInstantiated<Theme>?`, read as `theme?.instance`. The rewrite moves each such call to that function,
/// makes the parameter optional in it and in every function it hands the wrapper to, removes each function nothing
/// calls any more, and names the functions that remain of a removed one's name as the tree numbers them.
enum OptionalChannelRewrite {
	static func rewritten(_ nodeRecordsText: String, treeText: String) -> String? {
		var code = FunctionText(nodeRecordsText)
		var removedCalls = [String]()
		while let move = code.nextMove(treeText: treeText) {
			code.makeOptional(move.label, wrapperType: move.wrapperType, inFunctionNamed: move.target)
			code.retargetCalls(of: move.source, passingNilFor: move.label, to: move.target)
			removedCalls.append(move.source)
		}
		guard !removedCalls.isEmpty else { return nil }
		let removedNames = code.removeFunctionsNothingReferences(startingFrom: removedCalls)
		code.moveFunctionsBeforeFirstReference(removedCalls.filter { !removedNames.contains($0) })
		code.renumberFunctions(sharingNameWith: removedNames)
		return code.text
	}

	/// A call of `source` that passes `nil` for `label`, to move to `target`, which takes `label` as `wrapperType`.
	struct Move {
		let source: String
		let target: String
		let label: String
		let wrapperType: String
	}

	/// The wrappers whose instance answers a read of the unwrapped form.
	static let wrapperNames = ["LazilyInstantiated", "SendableLazilyInstantiated"]
}

/// Entry 28, one function for several properties of one type (lead, 2026-11-28). Laid out by type, the properties of one
/// type whose bodies are alike share one builder function, named for the first of them in the order the walk builds
/// them, never by label; the tree writes a copy for each property, under the property's own name. The rewrite gives each
/// later property's statement a copy of the shared function, declared just before the statement as the tree declares
/// it, and calls the copy there. A copy is the shared function with only its name changed, so the rewritten text equals
/// the tree's only where the tree's copies differ by name alone and every reader captures the same declarations; where
/// the first property's statement does not call the function under its own name, nothing is rewritten.
enum SharedFunctionRewrite {
	static func rewritten(_ nodeRecordsText: String, treeText: String) -> String? {
		var code = FunctionText(nodeRecordsText)
		var copied = false
		while code.copyNextSharedFunction(treeText: treeText) {
			copied = true
		}
		return copied ? code.text : nil
	}
}

extension FunctionText {
	/// Gives the next statement that calls a function named for an earlier property a copy of that function named for its
	/// own property, which the tree's text declares, and returns whether it found one.
	mutating func copyNextSharedFunction(treeText: String) -> Bool {
		for function in functions {
			let indentation = String(lines[function.range.lowerBound].prefix { $0 == " " })
			guard let property = Self.property(namedBy: function.name),
			      let scopeEnd = lines[function.range.upperBound...].firstIndex(where: { Self.closesScope(at: indentation, $0) })
			else { continue }
			let statements = Self.statementStarts(in: function.range.upperBound..<scopeEnd, indentation: indentation, of: lines)
			var callers = [(start: Int, property: String)]()
			for (position, start) in statements.enumerated() {
				let end = position + 1 < statements.count ? statements[position + 1] : scopeEnd
				guard lines[start..<end].contains(where: { Self.references(function.name, in: $0) }),
				      let statementProperty = Self.boundProperty(of: lines[start], indentation: indentation)
				else { continue }
				callers.append((start, statementProperty))
			}
			guard callers.first?.property == property else { continue }
			for caller in callers.dropFirst().reversed() {
				let copyName = "__safeDI_" + caller.property
				guard copyName != function.name, treeText.contains("func \(copyName)("),
				      !functions.contains(where: { $0.name == copyName })
				else { continue }
				let end = statements.first { $0 > caller.start } ?? scopeEnd
				for index in caller.start..<end {
					lines[index] = Self.replacingReferences(to: function.name, with: copyName, in: lines[index])
				}
				let copy = lines[function.range].enumerated().map { offset, line in
					offset == 0 ? Self.replacingReferences(to: function.name, with: copyName, in: line) : line
				}
				lines.insert(contentsOf: copy, at: caller.start)
				return true
			}
		}
		return false
	}

	/// The property a builder function named `__safeDI_<label>` builds.
	private static func property(namedBy functionName: String) -> String? {
		guard functionName.hasPrefix("__safeDI_") else { return nil }
		return String(functionName.dropFirst("__safeDI_".count))
	}

	/// Whether `line` closes the scope whose statements are at `indentation`.
	private static func closesScope(at indentation: String, _ line: String) -> Bool {
		let lineIndentation = line.prefix { $0 == " " }
		return lineIndentation.count < indentation.count && !line.dropFirst(lineIndentation.count).isEmpty
	}

	/// The first line of each statement in `range` whose indentation is `indentation`, a function declaration's included.
	private static func statementStarts(in range: Range<Int>, indentation: String, of lines: [String]) -> [Int] {
		range.filter { index in
			let line = lines[index]
			return line.hasPrefix(indentation) && line.dropFirst(indentation.count).first.map { $0 != " " && $0 != "}" } == true
		}
	}

	/// The label a statement's first line binds, `let <label>` or `let <label>: <type>`.
	private static func boundProperty(of line: String, indentation: String) -> String? {
		let statement = line.dropFirst(indentation.count)
		guard statement.hasPrefix("let ") else { return nil }
		let label = statement.dropFirst("let ".count).prefix { isIdentifierCharacter($0) }
		return label.isEmpty ? nil : String(label)
	}
}

/// Generated code as lines, read as the builder functions it declares.
struct FunctionText {
	init(_ text: String) {
		lines = text.components(separatedBy: "\n")
	}

	var text: String {
		lines.joined(separator: "\n")
	}

	private var lines: [String]

	struct Function {
		let name: String
		let parameters: [(label: String, type: String)]
		let returnType: String
		/// The lines of the declaration: its signature, its body and its closing brace.
		let range: Range<Int>
	}

	/// The functions the text declares, in order.
	var functions: [Function] {
		var functions = [Function]()
		for (index, line) in lines.enumerated() {
			let indentation = line.prefix { $0 == " " }
			var declaration = line.dropFirst(indentation.count)
			if declaration.hasPrefix("@Sendable nonisolated ") {
				declaration = declaration.dropFirst("@Sendable nonisolated ".count)
			}
			guard declaration.hasPrefix("func "), declaration.hasSuffix(" {"),
			      let open = declaration.firstIndex(of: "("),
			      let close = Self.matchingParenthesis(in: declaration, openedAt: open),
			      declaration[declaration.index(after: close)...].hasPrefix(" -> "),
			      let end = lines[index...].firstIndex(of: indentation + "}")
			else { continue }
			let returnType = declaration[declaration.index(after: close)...].dropFirst(" -> ".count).dropLast(" {".count)
			let parameters = Self.topLevelParts(of: declaration[declaration.index(after: open)..<close]).compactMap { part -> (label: String, type: String)? in
				guard let colon = part.range(of: ": ") else { return nil }
				return (String(part[..<colon.lowerBound]), String(part[colon.upperBound...]))
			}
			functions.append(Function(
				name: String(declaration[declaration.index(declaration.startIndex, offsetBy: "func ".count)..<open]),
				parameters: parameters,
				returnType: String(returnType),
				range: index..<(end + 1),
			))
		}
		return functions
	}

	/// The next call to move: a function that takes a label as an optional of a type and is called with `nil` for it,
	/// beside a function of its name that takes a wrapper of the type, which the tree's text declares optional.
	func nextMove(treeText: String) -> OptionalChannelRewrite.Move? {
		let functions = functions
		for source in functions {
			for (position, parameter) in source.parameters.enumerated() where parameter.type.hasSuffix("?") {
				guard callsPassNil(for: parameter.label, to: source) else { continue }
				let declaredType = String(parameter.type.dropLast())
				let wrapperTypes = OptionalChannelRewrite.wrapperNames.map { "\($0)<\(declaredType)>" }
				let target = functions.first { candidate in
					candidate.name != source.name
						&& Self.stem(of: candidate.name) == Self.stem(of: source.name)
						&& candidate.returnType == source.returnType
						&& candidate.parameters.map(\.label) == source.parameters.map(\.label)
						&& wrapperTypes.contains(candidate.parameters[position].type)
						&& treeText.contains("\(parameter.label): \(candidate.parameters[position].type)?")
				}
				guard let target else { continue }
				return OptionalChannelRewrite.Move(source: source.name, target: target.name, label: parameter.label, wrapperType: target.parameters[position].type)
			}
		}
		return nil
	}

	/// Makes `label`, a parameter of type `wrapperType`, optional in the function named `name` and in every function its
	/// body hands the parameter to under the same label, and reads the wrapper's instance through the optional.
	mutating func makeOptional(_ label: String, wrapperType: String, inFunctionNamed name: String) {
		var pending = [name]
		var visited = Set<String>()
		while let name = pending.popLast() {
			guard visited.insert(name).inserted, let function = functions.first(where: { $0.name == name }) else { continue }
			lines[function.range.lowerBound] = lines[function.range.lowerBound].replacingOccurrences(of: "\(label): \(wrapperType),", with: "\(label): \(wrapperType)?,")
				.replacingOccurrences(of: "\(label): \(wrapperType))", with: "\(label): \(wrapperType)?)")
			for index in function.range.dropFirst() {
				lines[index] = Self.replacingReferences(to: "\(label).instance", with: "\(label)?.instance", in: lines[index])
			}
			let body = lines[function.range.dropFirst()].joined(separator: "\n")
			for callee in functions where callee.parameters.contains(where: { $0.label == label && $0.type == wrapperType }) && body.contains("\(callee.name)(") && Self.arguments(ofCallsTo: callee.name, in: body).contains(where: { $0.contains("\(label): \(label)") }) {
				pending.append(callee.name)
			}
		}
	}

	/// Whether a call of `function` outside its own body passes `nil` for `label`.
	private func callsPassNil(for label: String, to function: Function) -> Bool {
		lines.indices.contains { index in
			!function.range.contains(index) && Self.arguments(ofCallsTo: function.name, in: lines[index]).contains { $0.contains("\(label): nil") }
		}
	}

	/// Renames each call of `source` that passes `nil` for `label` to a call of `target`.
	mutating func retargetCalls(of source: String, passingNilFor label: String, to target: String) {
		for index in lines.indices where Self.arguments(ofCallsTo: source, in: lines[index]).contains(where: { $0.contains("\(label): nil") }) {
			lines[index] = Self.replacingReferences(to: source, with: target, in: lines[index])
		}
	}

	/// Removes each function among `names` that nothing outside its own declaration references, then each function only
	/// a removed one referenced, and returns the names removed.
	mutating func removeFunctionsNothingReferences(startingFrom names: [String]) -> [String] {
		var pending = names
		var removed = [String]()
		while let name = pending.popLast() {
			let functions = functions
			guard let function = functions.first(where: { $0.name == name }),
			      !lines.indices.contains(where: { !function.range.contains($0) && Self.references(name, in: lines[$0]) })
			else { continue }
			let body = lines[function.range]
			pending += functions.map(\.name).filter { other in other != name && body.contains { Self.references(other, in: $0) } }
			lines.removeSubrange(function.range)
			removed.append(name)
		}
		return removed
	}

	/// Moves each function among `names`, which lost its first call, to just before the function that now references it
	/// first: a builder function is declared where its first caller is.
	mutating func moveFunctionsBeforeFirstReference(_ names: [String]) {
		for name in names {
			guard let function = functions.first(where: { $0.name == name }) else { continue }
			let declaration = Array(lines[function.range])
			lines.removeSubrange(function.range)
			guard let reference = lines.indices.first(where: { Self.references(name, in: lines[$0]) }),
			      let caller = functions.last(where: { $0.range.contains(reference) })
			else {
				lines.insert(contentsOf: declaration, at: function.range.lowerBound)
				continue
			}
			lines.insert(contentsOf: declaration, at: caller.range.lowerBound)
		}
	}

	/// Names the functions that share a name with one of `removedNames`, apart from its trailing underscores, in the order
	/// the text declares them: the name, then the name with one more underscore each, as names are claimed.
	mutating func renumberFunctions(sharingNameWith removedNames: [String]) {
		var renames = [String: String]()
		for stem in Set(removedNames.map(Self.stem)) {
			for (position, function) in functions.filter({ Self.stem(of: $0.name) == stem }).enumerated() {
				let name = stem + String(repeating: "_", count: position)
				guard name != function.name else { continue }
				renames[function.name] = name
			}
		}
		guard !renames.isEmpty else { return }
		for index in lines.indices {
			lines[index] = Self.renaming(renames, in: lines[index])
		}
	}

	// MARK: Reading a line

	/// `name` without the underscores a claim of a taken name appends.
	static func stem(of name: String) -> String {
		var stem = Substring(name)
		while stem.hasSuffix("_"), !stem.hasSuffix("__safeDI_") {
			stem = stem.dropLast()
		}
		return String(stem)
	}

	private static func isIdentifierCharacter(_ character: Character) -> Bool {
		character.isLetter || character.isNumber || character == "_"
	}

	/// The ranges of `name` in `line` where no identifier character is beside it.
	private static func referenceRanges(of name: String, in line: String) -> [Range<String.Index>] {
		var ranges = [Range<String.Index>]()
		var searchStart = line.startIndex
		while let range = line.range(of: name, range: searchStart..<line.endIndex) {
			let isBoundedBefore = range.lowerBound == line.startIndex || !isIdentifierCharacter(line[line.index(before: range.lowerBound)])
			let isBoundedAfter = range.upperBound == line.endIndex || !isIdentifierCharacter(line[range.upperBound])
			if isBoundedBefore, isBoundedAfter {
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
		var line = line
		for range in referenceRanges(of: name, in: line).reversed() {
			line.replaceSubrange(range, with: replacement)
		}
		return line
	}

	/// `line` with every reference to a key of `renames` replaced by its value, each read from the line as it was.
	private static func renaming(_ renames: [String: String], in line: String) -> String {
		var replacements = [(range: Range<String.Index>, name: String)]()
		for (old, new) in renames {
			replacements += referenceRanges(of: old, in: line).map { ($0, new) }
		}
		var line = line
		for replacement in replacements.sorted(by: { $0.range.lowerBound > $1.range.lowerBound }) {
			line.replaceSubrange(replacement.range, with: replacement.name)
		}
		return line
	}

	/// The argument lists of the calls of `name` in `text`, each split at its top-level commas.
	private static func arguments(ofCallsTo name: String, in text: String) -> [String] {
		referenceRanges(of: name, in: text).flatMap { range -> [String] in
			guard range.upperBound < text.endIndex, text[range.upperBound] == "(",
			      let close = matchingParenthesis(in: text[...], openedAt: range.upperBound)
			else { return [] }
			return topLevelParts(of: text[text.index(after: range.upperBound)..<close])
		}
	}

	private static func matchingParenthesis(in text: Substring, openedAt open: String.Index) -> String.Index? {
		var depth = 0
		for index in text[open...].indices {
			switch text[index] {
			case "(": depth += 1
			case ")":
				depth -= 1
				if depth == 0 {
					return index
				}
			default: break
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
			case "(", "<", "[": depth += 1
			// The `>` of a function type's arrow closes nothing.
			case ">" where part.hasSuffix("-"): break
			case ")", ">", "]": depth -= 1
			default: break
			}
			if character == ",", depth == 0 {
				parts.append(part.trimmingCharacters(in: .whitespaces))
				part = ""
			} else {
				part.append(character)
			}
		}
		if !part.isEmpty {
			parts.append(part.trimmingCharacters(in: .whitespaces))
		}
		return parts
	}
}

/// Entry 24, a filled call's root laid out by the type key. Node records lay out a root that calls a seam it fills as the
/// type key lays out every root it lays out (entry 7): each builder function is declared once, where the tree declares
/// it again in each parent that builds it, at the top of the body that holds what it reads, a fill's functions at the top of the fill's body, each taking as parameters what the tree's
/// function, nested where it is built, captures. The rewrite takes every function out of both texts, innermost first
/// (`FlattenedFunctionText`): where the two leave the same text and take out the same distinct functions, the records' text is
/// the tree's but for where it declares its functions and what they take, and the rewrite returns the tree's text. A
/// text that declares no fill's dispatcher is never rewritten.
enum FilledCallFunctionsRewrite {
	static func rewritten(_ nodeRecordsText: String, treeText: String) -> String? {
		guard holdsAFilledCall(nodeRecordsText), FlattenedFunctionText(nodeRecordsText) == FlattenedFunctionText(treeText) else { return nil }
		return treeText
	}

	/// Whether `text` declares a fill's dispatcher: a function whose result is the carrier of a seam's hole.
	static func holdsAFilledCall(_ text: String) -> Bool {
		text.components(separatedBy: "\n").contains { line in
			FlattenedFunctionText.declaredName(in: line) != nil && line.range(of: #"-> [A-Za-z0-9_.]*\.__safeDI_[A-Za-z0-9_]*Carrier[A-Za-z0-9_]*<"#, options: .regularExpression) != nil
		}
	}
}

/// Entry 52, a rename laid out by type (lead, 2026-11-30). Node records lay out a root that holds a rename, a label-keeping
/// one among them, as the type key lays out every root it lays out: a function that reads a rename is declared once, at
/// the top of the body that holds what the rename reads, and is handed that read as a parameter, where the tree nests it
/// in the function that binds the read and lets it capture the read. The functions a claim of a taken name tells apart
/// with a trailing underscore are the tree's functions of one name, nested in different bodies. The rewrite applies only
/// to a text in which a function binds a rename from one of its own parameters, and returns the tree's text where the
/// two texts leave the same text and the same distinct functions once every function is taken out
/// (`FlattenedFunctionText`) and each function is named for its body (`declaresTheTreesFunctions(_:treeText:)`): the
/// records' text is the tree's but for where it declares its functions, what they take and what they are named. A root
/// the type key lays out so may also share one function among properties of one type (entry 28) and pass `nil` to the
/// function of a read received only if available (entry 13), which the tree's layout leaves no text to rewrite first.
/// Entry 55, an inner builder declared apart (lead, 2026-11-30). Where the tree nests a builder's function inside the
/// function of another builder of the same name, which it shadows, node records declare one of the two, at the root or
/// in a nearer body, under the name a claim of a taken name tells apart with a trailing underscore. The rewrite applies
/// only to a text that declares such a name, where the tree's text declares the name without the underscore more than
/// once and the name itself never, and returns the tree's text where the two texts declare the same functions once each
/// is named for its body (`RenameByTypeRewrite.declaresTheTreesFunctions(_:treeText:)`).
enum ShadowedBuilderRewrite {
	static func rewritten(_ nodeRecordsText: String, treeText: String) -> String? {
		guard declaresANameApartThatTheTreeShadows(nodeRecordsText, treeText: treeText),
		      RenameByTypeRewrite.declaresTheTreesFunctions(nodeRecordsText, treeText: treeText)
		else { return nil }
		return treeText
	}

	/// Whether the records' text declares a function `name_` where the tree's text declares no `name_` and declares `name`
	/// in two bodies or more.
	static func declaresANameApartThatTheTreeShadows(_ nodeRecordsText: String, treeText: String) -> Bool {
		var treeDeclarations = [String: Int]()
		for name in treeText.components(separatedBy: "\n").compactMap(FlattenedFunctionText.declaredName(in:)) {
			treeDeclarations[name, default: 0] += 1
		}
		return nodeRecordsText.components(separatedBy: "\n").contains { line in
			guard let name = FlattenedFunctionText.declaredName(in: line), name.hasSuffix("_"), treeDeclarations[name] == nil else { return false }
			return treeDeclarations[String(name.dropLast()), default: 0] > 1
		}
	}
}

/// Entry 56, a function reused where the tree nests a fresh copy (lead, 2026-11-30). Where the tree writes a fresh
/// nested function for a place it enters again, node records call a function they declare already, the enclosing one or
/// another of the same body, under whatever name it has. The records' function builds the same value in the same order
/// (2.4.5's values and creation order match on the seeds that ship one), and in a graph generate refuses only the
/// observer sees the difference. The rewrite applies only to a text that is the tree's text with some of its functions
/// left out, each function it keeps declared where the tree declares it, and returns the tree's text where the two
/// texts declare the same functions once each is named for its body
/// (`RenameByTypeRewrite.declaresTheTreesFunctions(_:treeText:)`).
enum ReusedFunctionRewrite {
	static func rewritten(_ nodeRecordsText: String, treeText: String) -> String? {
		guard leavesOutFunctionsTheTreeDeclares(nodeRecordsText, treeText: treeText),
		      RenameByTypeRewrite.declaresTheTreesFunctions(nodeRecordsText, treeText: treeText)
		else { return nil }
		return treeText
	}

	/// Whether the records' text is the tree's with some of its functions left out: a call the tree makes of a fresh copy
	/// the records make of a function they declare already, the enclosing one or another. Each function the records declare
	/// is declared where the tree declares it, in the body of the same functions and between the same lines, and every
	/// other line is the tree's but for which function it names.
	static func leavesOutFunctionsTheTreeDeclares(_ nodeRecordsText: String, treeText: String) -> Bool {
		let leftOut = Set(declarationPaths(in: treeText)).subtracting(declarationPaths(in: nodeRecordsText))
		guard !leftOut.isEmpty else { return false }
		return outline(of: nodeRecordsText, leavingOut: []) == outline(of: treeText, leavingOut: leftOut)
	}

	/// The path of each function `text` declares, in order: the names of the functions that hold it and its own name, and
	/// whether it is the `@Sendable` copy.
	private static func declarationPaths(in text: String) -> [String] {
		outline(of: text, leavingOut: []).filter { $0.hasPrefix(declarationMark) }
	}

	/// `text`'s lines, each function declaration written as its path and every other line with each generated name written
	/// alike, without the functions whose path is in `leavingOut`.
	private static func outline(of text: String, leavingOut: Set<String>) -> [String] {
		var outline = [String]()
		var holders = [(indentation: Int, name: String)]()
		var leftOutClose: String?
		for line in text.components(separatedBy: "\n") {
			if let close = leftOutClose {
				if line == close {
					leftOutClose = nil
				}
			} else if let name = FlattenedFunctionText.declaredName(in: line) {
				let indentation = line.prefix { $0 == " " }.count
				holders.removeAll { $0.indentation >= indentation }
				let path = declarationMark + (holders.map(\.name) + [name]).joined(separator: "/") + (line.contains("@Sendable ") ? " @Sendable" : "")
				if leavingOut.contains(path) {
					leftOutClose = String(repeating: " ", count: indentation) + "}"
				} else {
					holders.append((indentation, name))
					outline.append(path)
				}
			} else {
				outline.append(line.replacingOccurrences(of: "__safeDI_[A-Za-z0-9_]*", with: "__safeDI_", options: .regularExpression))
			}
		}
		return outline
	}

	private static let declarationMark = "func "
}

enum RenameByTypeRewrite {
	static func rewritten(_ nodeRecordsText: String, treeText: String) -> String? {
		guard bindsARenameFromAParameter(nodeRecordsText), declaresTheTreesFunctions(nodeRecordsText, treeText: treeText) else { return nil }
		return treeText
	}

	/// Whether the records' text declares the tree's functions wherever it declares them: each function named apart by the
	/// body that declares it, each call passing `nil` made a call of a copy that reads it, flattened, and named for what it
	/// declares, the two texts are equal.
	static func declaresTheTreesFunctions(_ nodeRecordsText: String, treeText: String) -> Bool {
		let nodeRecordsFunctions = FlattenedFunctionText(withNilSpecialized(withEachDeclarationNamedApart(nodeRecordsText)))
		let treeFunctions = FlattenedFunctionText(withEachDeclarationNamedApart(treeText))
		// One round for each function a call can stand on, the same for both texts: a name stands for a body, its calls' names
		// among it, once every function it calls was named.
		let rounds = max(nodeRecordsFunctions.functions.count, treeFunctions.functions.count) + 1
		return namedByContent(nodeRecordsFunctions, rounds: rounds) == namedByContent(treeFunctions, rounds: rounds)
	}

	/// `text`'s distinct functions and remainder with each function named for what it declares, so that functions of one
	/// body are one, as properties of one type share the first property's function (entry 28) where the type key lays the
	/// root out. Every function starts with one name, and each of `rounds` rounds names a function for its bodies as the last
	/// round named the functions they call; a name that came from the text's own spelling would stay in the name of a
	/// function that calls itself, or two that call each other, whatever the rounds.
	static func namedByContent(_ text: FlattenedFunctionText, rounds: Int) -> (functions: [[String]], remainder: [String]) {
		let names = text.functions.compactMap { $0.first.flatMap(FlattenedFunctionText.declaredName(in:)) }
		guard names.count == text.functions.count else { return (text.functions, text.remainder) }
		// A name declared again in another scope, or as the `@Sendable` copy, is named for every body it declares.
		let bodies = text.functions.indices.map { index in
			[text.functions[index][0].replacingOccurrences(of: "@Sendable nonisolated ", with: "").replacingOccurrences(of: "func " + names[index] + "(", with: "func (")] + text.functions[index].dropFirst()
		}
		var nameByOld = Dictionary(names.map { ($0, "__content") }, uniquingKeysWith: { first, _ in first })
		func renamed(_ line: String) -> String {
			nameByOld.sorted { $0.key.count > $1.key.count }.reduce(line) { line, renaming in
				line.replacingOccurrences(of: "(?<![A-Za-z0-9_])" + renaming.key + "(?![A-Za-z0-9_])", with: renaming.value, options: .regularExpression)
			}
		}
		for _ in 0..<rounds {
			var keysByName = [String: Set<[String]>]()
			for index in bodies.indices {
				keysByName[names[index], default: []].insert(bodies[index].map(renamed))
			}
			var next = [String: String]()
			for (name, keys) in keysByName {
				var hash: UInt64 = 14_695_981_039_346_656_037
				for byte in keys.sorted(by: { $0.lexicographicallyPrecedes($1) }).joined().joined(separator: "\n").utf8 {
					hash = (hash ^ UInt64(byte)) &* 1_099_511_628_211
				}
				next[name] = "__content" + String(hash, radix: 16)
			}
			nameByOld = next
		}
		var functions = [[String]]()
		for function in text.functions.map({ $0.map(renamed) }).sorted(by: { $0.lexicographicallyPrecedes($1) }) where functions.last != function {
			functions.append(function)
		}
		return (functions, text.remainder.map(renamed))
	}

	/// `text` with each function declaration given a name of its own, and each use of a name spelled as the declaration
	/// it resolves to: the one of that name declared in the innermost body that holds the use. Flattening then keeps two
	/// functions of one name in two bodies apart.
	static func withEachDeclarationNamedApart(_ text: String) -> String {
		var lines = text.components(separatedBy: "\n")
		let declarations = lines.indices.compactMap { index -> (name: String, body: Range<Int>)? in
			guard let name = FlattenedFunctionText.declaredName(in: lines[index]) else { return nil }
			let indentation = lines[index].prefix { $0 == " " }.count
			guard indentation >= 4 else { return (name, lines.indices) }
			let outer = String(repeating: " ", count: indentation - 4)
			guard let open = lines[..<index].lastIndex(where: { $0.hasPrefix(outer) && !$0.hasPrefix(outer + " ") && $0.hasSuffix("{") }),
			      let close = lines[index...].firstIndex(of: outer + "}")
			else { return (name, lines.indices) }
			// The body starts after the line that opens it: that line's own name is the enclosing body's, as a function the
			// tree nests in a function of the same name shadows that name only inside.
			return (name, (open + 1)..<(close + 1))
		}
		let names = Set(declarations.map(\.name))
		for index in lines.indices {
			for name in names where lines[index].contains(name) {
				let candidates = declarations.indices.filter { declarations[$0].name == name && declarations[$0].body.contains(index) }
				guard let innermost = candidates.min(by: { declarations[$0].body.count < declarations[$1].body.count }) else { continue }
				lines[index] = lines[index].replacingOccurrences(of: "(?<![A-Za-z0-9_])" + name + "(?![A-Za-z0-9_])", with: "\(name)__declaration\(innermost)", options: .regularExpression)
			}
		}
		return lines.joined(separator: "\n")
	}

	/// `text` with each call that passes `nil` for a parameter of a function `text` declares made a call of a copy of the
	/// function that reads `nil` for it, as the tree declares one (entry 13: laid out from the facts, a call that passes
	/// `nil` for a read received only if available goes to the function that takes the read in its declared form).
	static func withNilSpecialized(_ text: String) -> String {
		var lines = text.components(separatedBy: "\n")
		var copies = 0
		var copiedNames = Set<String>()
		for _ in 0..<64 {
			guard let call = lines.indices.lazy.compactMap({ index in nilCall(in: lines[index]).map { (index: index, call: $0) } }).first,
			      let declaration = lines.firstIndex(where: { FlattenedFunctionText.declaredName(in: $0) == call.call.name })
			else { break }
			let indentation = String(lines[declaration].prefix { $0 == " " })
			guard let end = lines[(declaration + 1)...].firstIndex(of: indentation + "}") else { break }
			copies += 1
			copiedNames.insert(call.call.name)
			let copyName = call.call.name + "__nil\(copies)"
			var copy = Array(lines[declaration...end])
			copy[0] = copy[0].replacingOccurrences(of: "func " + call.call.name + "(", with: "func " + copyName + "(")
			for label in call.call.nilLabels {
				for index in copy.indices.dropFirst() {
					let isRebinding = copy[index].contains("let \(label):") || copy[index].contains("let \(label) =")
					copy[index] = copy[index].replacingOccurrences(of: "(?<![A-Za-z0-9_.])" + label + "(?![A-Za-z0-9_:])", with: "nil", options: .regularExpression).replacingOccurrences(of: "nil?.instance", with: "nil")
					if isRebinding {
						copy[index] = copy[index].replacingOccurrences(of: "let nil", with: "let " + label)
						break
					}
				}
			}
			lines[call.index] = lines[call.index].replacingOccurrences(of: call.call.text, with: copyName + "(" + call.call.keptArguments.joined(separator: ", ") + ")")
			lines.insert(contentsOf: copy, at: end + 1)
		}
		// A copied function every call of which passed `nil` is left with no call once each call goes to a copy: the tree
		// declares none of them. Only a copied function is dropped, so a function the records leave with no call stays.
		while let declaration = lines.indices.first(where: { index in
			guard let name = FlattenedFunctionText.declaredName(in: lines[index]), copiedNames.contains(name) else { return false }
			let indentation = String(lines[index].prefix { $0 == " " })
			let end = lines[(index + 1)...].firstIndex(of: indentation + "}") ?? lines.endIndex - 1
			return !lines.indices.contains { other in
				!(index...end).contains(other) && lines[other].range(of: "(?<![A-Za-z0-9_])" + name + "(?![A-Za-z0-9_])", options: .regularExpression) != nil
			}
		}) {
			let indentation = String(lines[declaration].prefix { $0 == " " })
			let end = lines[(declaration + 1)...].firstIndex(of: indentation + "}") ?? lines.endIndex - 1
			lines.removeSubrange(declaration...end)
		}
		// The function that keeps the parameter takes the wrapper itself, read as `x.instance`, where the copy reads `nil`.
		return lines.joined(separator: "\n").replacingOccurrences(of: "?.instance", with: ".instance")
	}

	/// The first call of a declared builder function in `line` that passes `nil` for a parameter.
	private static func nilCall(in line: String) -> (text: String, name: String, nilLabels: [String], keptArguments: [String])? {
		guard let match = line.range(of: "__safeDI_[A-Za-z0-9_]+\\([^()]*: nil[^()]*\\)", options: .regularExpression) else { return nil }
		let text = String(line[match])
		guard let open = text.firstIndex(of: "(") else { return nil }
		let arguments = text[text.index(after: open)..<text.index(before: text.endIndex)].components(separatedBy: ", ")
		let nilLabels = arguments.filter { $0.hasSuffix(": nil") }.map { String($0.dropLast(": nil".count)) }
		return (text, String(text[..<open]), nilLabels, arguments.filter { !$0.hasSuffix(": nil") })
	}

	/// Whether a function `text` declares binds a rename, `let x: T = y // Declared as Type.x`, from a parameter of its own.
	static func bindsARenameFromAParameter(_ text: String) -> Bool {
		let lines = text.components(separatedBy: "\n")
		return lines.indices.contains { index in
			let line = lines[index]
			guard FlattenedFunctionText.declaredName(in: line) != nil, let function = line.range(of: "func "),
			      let open = line[function.upperBound...].firstIndex(of: "("), let close = line.lastIndex(of: ")"), open < close
			else { return false }
			let parameters = Set(line[line.index(after: open)..<close].components(separatedBy: ", ").compactMap { $0.split(separator: ":").first.map(String.init) })
			let indentation = String(line.prefix { $0 == " " })
			guard let end = lines[(index + 1)...].firstIndex(of: indentation + "}") else { return false }
			return lines[(index + 1)..<end].contains { statement in
				guard statement.hasPrefix(indentation + "    let "), let equals = statement.range(of: " = "), let comment = statement.range(of: " // Declared as ") else { return false }
				// The parameter itself, or the instance of the wrapper it is.
				var value = Substring(statement[equals.upperBound..<comment.lowerBound])
				for suffix in ["?.instance", ".instance"] where value.hasSuffix(suffix) {
					value = value.dropLast(suffix.count)
				}
				return parameters.contains(String(value))
			}
		}
	}
}

/// Generated code with every function it declares taken out, innermost first: what remains, and the distinct functions,
/// sorted, each without the functions it declared and without its indentation. Every call of a function taken out, its declaration's
/// parameter list among them, takes no arguments, and a wrapper made of a closure that only calls one, `Instantiator<T> {`
/// with the call on the next line, is the wrapper made of the function, `Instantiator<T>(name)`.
struct FlattenedFunctionText: Equatable {
	let remainder: [String]
	let functions: [[String]]

	init(_ text: String) {
		var lines = text.components(separatedBy: "\n")
		var functions = [[String]]()
		var names = Set<String>()
		while let function = Self.innermostFunction(in: lines) {
			names.insert(function.name)
			var declaration = lines[function.range].map { $0.hasPrefix(function.indentation) ? String($0.dropFirst(function.indentation.count)) : $0 }
			// A function declared inside a `@Sendable` function is spelled as the `@Sendable` one the type key declares outside
			// it, which that function calls (entry 24, lead 11-28 05:07Z).
			if !Self.isSendableDeclaration(declaration[0]), Self.isInsideSendableFunction(function.range, in: lines),
			   let keyword = declaration[0].range(of: "func ")
			{
				declaration[0].replaceSubrange(keyword, with: Self.sendablePrefix + "func ")
			}
			functions.append(declaration)
			lines.removeSubrange(function.range)
		}
		remainder = Self.erasingArguments(ofCallsTo: names, in: lines)
		// The tree declares a function again in each parent that builds it, where the type key declares it once.
		var distinct = [[String]]()
		for function in functions.map({ Self.erasingArguments(ofCallsTo: names, in: $0) }).sorted(by: { $0.lexicographicallyPrecedes($1) }) where distinct.last != function {
			distinct.append(function)
		}
		self.functions = distinct
	}

	/// The name of the function `line` declares, after its attributes and modifiers, or `nil`.
	static func declaredName(in line: String) -> String? {
		var declaration = line.drop { $0 == " " }
		while declaration.hasPrefix("@") || declaration.hasPrefix("nonisolated ") {
			guard let space = declaration.firstIndex(of: " ") else { return nil }
			declaration = declaration[declaration.index(after: space)...]
		}
		guard declaration.hasPrefix("func "), declaration.hasSuffix(" {"), let open = declaration.firstIndex(of: "(") else { return nil }
		return String(declaration[declaration.index(declaration.startIndex, offsetBy: "func ".count)..<open])
	}

	private static let sendablePrefix = "@Sendable nonisolated "

	/// Whether `line` declares a `@Sendable` function, whatever attributes, such as `@inline(never)`, come before the mark.
	private static func isSendableDeclaration(_ line: String) -> Bool {
		guard declaredName(in: line) != nil, let keyword = line.range(of: "func ") else { return false }
		return (" " + line[..<keyword.lowerBound]).contains(" " + sendablePrefix)
	}

	/// Whether a `@Sendable` function `lines` declare holds `range`.
	private static func isInsideSendableFunction(_ range: Range<Int>, in lines: [String]) -> Bool {
		lines[..<range.lowerBound].indices.contains { index in
			let line = lines[index]
			let indentation = String(line.prefix { $0 == " " })
			guard isSendableDeclaration(line),
			      let end = lines[(index + 1)...].firstIndex(of: indentation + "}")
			else { return false }
			return end >= range.upperBound
		}
	}

	/// The first function `lines` declare whose body declares none.
	private static func innermostFunction(in lines: [String]) -> (name: String, indentation: String, range: Range<Int>)? {
		let declarations = lines.indices.compactMap { index in declaredName(in: lines[index]).map { (index: index, name: $0) } }
		for declaration in declarations {
			let indentation = String(lines[declaration.index].prefix { $0 == " " })
			guard let end = lines[(declaration.index + 1)...].firstIndex(of: indentation + "}"),
			      !declarations.contains(where: { declaration.index < $0.index && $0.index < end })
			else { continue }
			return (declaration.name, indentation, declaration.index..<(end + 1))
		}
		return nil
	}

	private static func erasingArguments(ofCallsTo names: Set<String>, in lines: [String]) -> [String] {
		let erased = lines.map { line in names.reduce(line) { line, name in erasingArguments(ofCallsTo: name, in: line) } }
		var result = [String]()
		var index = 0
		while index < erased.count {
			let line = erased[index]
			if line.hasSuffix("> {"), index + 2 < erased.count,
			   erased[index + 2] == String(line.prefix { $0 == " " }) + "}",
			   let called = names.first(where: { erased[index + 1].drop { $0 == " " } == "\($0)()" })
			{
				result.append(String(line.dropLast(" {".count)) + "(\(called))")
				index += 3
			} else {
				result.append(line)
				index += 1
			}
		}
		return result
	}

	/// `line` with the argument list of each call of `name` emptied.
	private static func erasingArguments(ofCallsTo name: String, in line: String) -> String {
		var line = line
		var searchStart = line.startIndex
		while let range = line.range(of: name + "(", range: searchStart..<line.endIndex) {
			let isBoundedBefore = range.lowerBound == line.startIndex || !isIdentifierCharacter(line[line.index(before: range.lowerBound)])
			let open = line.index(before: range.upperBound)
			guard isBoundedBefore, let close = matchingParenthesis(in: line, openedAt: open) else {
				searchStart = range.upperBound
				continue
			}
			line.removeSubrange(line.index(after: open)..<close)
			searchStart = line.index(after: open)
		}
		return line
	}

	private static func isIdentifierCharacter(_ character: Character) -> Bool {
		character.isLetter || character.isNumber || character == "_"
	}

	private static func matchingParenthesis(in line: String, openedAt open: String.Index) -> String.Index? {
		var depth = 0
		for index in line[open...].indices {
			if line[index] == "(" {
				depth += 1
			} else if line[index] == ")" {
				depth -= 1
				if depth == 0 {
					return index
				}
			}
		}
		return nil
	}
}

/// Entry 24 on one function (lead, 11-28): where a plain builder and a `@Sendable` builder of a root each open a cycle on
/// one type whose body is the same, node records write one `@Sendable` function, declared at the top of the root's body
/// and named after the first place in graph order, and the plain builder's function closes its cycle by calling it. The
/// tree declares the `@Sendable` function where the root builds its place, named after that place, and closes the plain
/// cycle on the plain builder's own function. The rewrite makes each plain function of the root's body that calls the
/// `@Sendable` one call itself instead, and moves the `@Sendable` function to just before the first binding of the root's
/// body that reads it, named after that binding. The shared function is the first `@Sendable` function of the root's body
/// whose body a plain one's equals, not merely the first `@Sendable` one. Node records also declare at the top of the
/// root's body each `@Sendable` function the plain function reads, which the tree declares just before the binding of the
/// first function of the root's body that refers to it; the rewrite moves each there. A text whose root's body declares
/// no `@Sendable` function a plain one calls is never rewritten.
enum SharedCycleFunctionRewrite {
	static func rewritten(_ nodeRecordsText: String, treeText: String) -> String? {
		guard nodeRecordsText != treeText else { return nil }
		let lines = nodeRecordsText.components(separatedBy: "\n")
		let declarations = lines.indices.compactMap { index in declaredName(in: lines[index]).map { (index: index, name: $0) } }
		for shared in declarations where lines[shared.index].drop(while: { $0 == " " }).hasPrefix(sendablePrefix) {
			if let rewritten = rewritten(lines, sharing: shared, declarations: declarations) {
				return rewritten
			}
		}
		return nil
	}

	private static func rewritten(_ lines: [String], sharing shared: (index: Int, name: String), declarations: [(index: Int, name: String)]) -> String? {
		var lines = lines
		let indentation = String(lines[shared.index].prefix { $0 == " " })
		// Each function of the root's body, by the range of its lines.
		let functions: [(name: String, range: ClosedRange<Int>)] = declarations.compactMap { declaration in
			guard lines[declaration.index].prefix(while: { $0 == " " }).count == indentation.count,
			      let end = lines[(declaration.index + 1)...].firstIndex(of: indentation + "}")
			else { return nil }
			return (declaration.name, declaration.index...end)
		}
		guard let sharedRange = functions.first(where: { $0.name == shared.name })?.range else { return nil }
		// A plain function whose body is the shared function's, each call of the shared function a call of itself.
		var callsItself = false
		for function in functions where function.name != shared.name && !lines[function.range.lowerBound].drop(while: { $0 == " " }).hasPrefix(sendablePrefix) {
			let bodyRange = (function.range.lowerBound + 1)..<(function.range.upperBound + 1)
			let body = lines[bodyRange].map { replacingWord(shared.name, with: function.name, in: $0) }
			let sharedBody = lines[(sharedRange.lowerBound + 1)..<(sharedRange.upperBound + 1)].map { replacingWord(shared.name, with: function.name, in: $0) }
			guard body == sharedBody, body != Array(lines[bodyRange]) else { continue }
			lines.replaceSubrange(bodyRange, with: body)
			callsItself = true
		}
		guard callsItself else { return nil }
		let sharedLines = Array(lines[sharedRange])
		lines.removeSubrange(sharedRange)
		let remainingFunctionRanges = functions.filter { $0.name != shared.name }.map { $0.range.lowerBound > sharedRange.upperBound ? ($0.range.lowerBound - sharedLines.count)...($0.range.upperBound - sharedLines.count) : $0.range }
		guard let reader = lines.indices.first(where: { index in !remainingFunctionRanges.contains { $0.contains(index) } && containsWord(shared.name, in: lines[index]) }),
		      let binding = lines[...reader].lastIndex(where: { $0.hasPrefix(indentation + "let ") })
		else { return nil }
		let label = lines[binding].dropFirst(indentation.count + "let ".count).prefix { $0.isLetter || $0.isNumber || $0 == "_" }
		// The tree names the function after the binding, with `_` appended while another function of the text has that name.
		var name = "__safeDI_" + label
		while name != shared.name, lines.contains(where: { containsWord(name, in: $0) }) {
			name += "_"
		}
		lines.insert(contentsOf: sharedLines, at: binding)
		lines = lines.map { replacingWord(shared.name, with: name, in: $0) }
		while let moved = movingNextSendableFunctionToItsReader(in: lines, indentation: indentation) {
			lines = moved
		}
		return lines.joined(separator: "\n")
	}

	/// `lines` with the next `@Sendable` function declared at the top of the root's body, before its first binding and its
	/// first function that is not `@Sendable`, that a function of the body declared after it refers to, moved to just
	/// before the binding that follows that function; `nil` where there is none.
	private static func movingNextSendableFunctionToItsReader(in lines: [String], indentation: String) -> [String]? {
		let functions: [(name: String, range: ClosedRange<Int>, isSendable: Bool)] = lines.indices.compactMap { index in
			guard lines[index].prefix(while: { $0 == " " }).count == indentation.count,
			      let name = declaredName(in: lines[index]),
			      let end = lines[(index + 1)...].firstIndex(of: indentation + "}")
			else { return nil }
			return (name, index...end, lines[index].dropFirst(indentation.count).hasPrefix(sendablePrefix))
		}
		// The top of the body ends at its first binding or its first function that is not `@Sendable`.
		guard let topEnd = lines.indices.first(where: { index in
			lines[index].hasPrefix(indentation + "let ") || functions.contains { $0.range.lowerBound == index && !$0.isSendable }
		}) else { return nil }
		for function in functions where function.isSendable && function.range.upperBound < topEnd {
			guard let reader = functions.first(where: { $0.range.lowerBound > function.range.upperBound && lines[$0.range].contains { containsWord(function.name, in: $0) } }),
			      let binding = lines[(reader.range.upperBound + 1)...].firstIndex(where: { $0.hasPrefix(indentation + "let ") })
			else { continue }
			var moved = lines
			let declaration = Array(moved[function.range])
			moved.insert(contentsOf: declaration, at: binding)
			moved.removeSubrange(function.range)
			return moved
		}
		return nil
	}

	private static let sendablePrefix = "@Sendable nonisolated "

	/// The name of the function `line` declares, after its attributes and modifiers, or `nil`.
	private static func declaredName(in line: String) -> String? {
		var declaration = line.drop { $0 == " " }
		while declaration.hasPrefix("@") || declaration.hasPrefix("nonisolated ") {
			guard let space = declaration.firstIndex(of: " ") else { return nil }
			declaration = declaration[declaration.index(after: space)...]
		}
		guard declaration.hasPrefix("func "), declaration.hasSuffix(" {"), let open = declaration.firstIndex(of: "(") else { return nil }
		return String(declaration[declaration.index(declaration.startIndex, offsetBy: "func ".count)..<open])
	}

	private static func containsWord(_ word: String, in line: String) -> Bool {
		replacingWord(word, with: "", in: line) != line
	}

	/// `line` with each occurrence of the identifier `word` replaced by `replacement`.
	private static func replacingWord(_ word: String, with replacement: String, in line: String) -> String {
		var result = ""
		var remainder = Substring(line)
		while let range = remainder.range(of: word) {
			let isBoundedBefore = range.lowerBound == remainder.startIndex ? (result.last.map { !isIdentifierCharacter($0) } ?? true) : !isIdentifierCharacter(remainder[remainder.index(before: range.lowerBound)])
			let isBoundedAfter = range.upperBound == remainder.endIndex || !isIdentifierCharacter(remainder[range.upperBound])
			result += remainder[..<range.lowerBound]
			result += isBoundedBefore && isBoundedAfter ? replacement : word
			remainder = remainder[range.upperBound...]
		}
		return result + remainder
	}

	private static func isIdentifierCharacter(_ character: Character) -> Bool {
		character.isLetter || character.isNumber || character == "_"
	}
}

/// Entry 24 across families (lead, 11-30): where a type a root builds holds a plain builder and a `@Sendable` builder
/// of one type on a cycle (or the plain and `@Sendable` families each reach the cycle), node records write one
/// `@Sendable` set of the cycle's functions, which the plain family calls too; the tree writes a set per family, the
/// plain one closing its cycle on itself. The rewrite returns the tree's text where the two texts build the same values:
/// each text is read as functions in lexical scopes, every `__safeDI_` name a line spells resolved to the function
/// nearest it, as Swift resolves it, and the texts are equal where their lines outside functions are equal token for
/// token, a function name of one text standing for the function the other text's line names at that token, and each
/// pair of functions so met has equal parameters and result, and equal bodies by the same rule, read coinductively. So a
/// call whose argument is another value, a value of another name, a swapped, dropped or added argument, or a function
/// that takes another parameter, is no pair, and the text is not rewritten. A function the tree writes `@Sendable` is
/// one the records write `@Sendable`, and some function of the records stands for a plain and a `@Sendable` function of
/// the tree, which is the entry's difference; a text without it is not this entry's.
enum SharedCycleFunctionsAcrossFamiliesRewrite {
	static func rewritten(_ nodeRecordsText: String, treeText: String) -> String? {
		guard nodeRecordsText != treeText else { return nil }
		let records = Scope(lines: nodeRecordsText.components(separatedBy: "\n"))
		let tree = Scope(lines: treeText.components(separatedBy: "\n"))
		var comparison = Comparison()
		guard comparison.statementsAgree(records.statements, in: [records], tree.statements, in: [tree]) else { return nil }
		var pairsChecked = Set<PairKey>()
		while let pair = comparison.pending.popLast() {
			guard pairsChecked.insert(PairKey(records: pair.records.identity, tree: pair.tree.identity)).inserted else { continue }
			guard comparison.functionsAgree(pair.records, pair.tree) else { return nil }
		}
		let sharesAcrossFamilies = comparison.treeFunctionsByRecordsFunction.values.contains { functions in
			functions.contains { $0.isSendable } && functions.contains { !$0.isSendable }
		}
		return sharesAcrossFamilies ? treeText : nil
	}

	/// A function a text declares: its name, its declaration without attributes and name, whether it is `@Sendable`,
	/// and the scope of its body.
	private final class Function {
		let name: String
		let signature: String
		let isSendable: Bool
		let body: Scope
		let identity: Int

		init(name: String, signature: String, isSendable: Bool, body: Scope, identity: Int) {
			self.name = name
			self.signature = signature
			self.isSendable = isSendable
			self.body = body
			self.identity = identity
		}
	}

	/// The lines of a block, the functions it declares taken out of its statements.
	private final class Scope {
		var statements = [String]()
		var functions = [String: Function]()

		convenience init(lines: [String]) {
			var nextIdentity = 0
			self.init(lines: lines[...], nextIdentity: &nextIdentity)
		}

		init(lines: ArraySlice<String>, nextIdentity: inout Int) {
			var index = lines.startIndex
			while index < lines.endIndex {
				let line = lines[index]
				let indentation = line.prefix { $0 == " " || $0 == "\t" }
				guard let declaration = Scope.declaration(in: line),
				      let end = lines[(index + 1)...].firstIndex(of: indentation + "}")
				else {
					statements.append(line.trimmingCharacters(in: .whitespaces))
					index += 1
					continue
				}
				let body = Scope(lines: lines[(index + 1)..<end], nextIdentity: &nextIdentity)
				nextIdentity += 1
				functions[declaration.name] = Function(name: declaration.name, signature: declaration.signature, isSendable: declaration.isSendable, body: body, identity: nextIdentity)
				index = end + 1
			}
		}

		/// The function `line` declares: its name, what follows the name, and whether an attribute makes it `@Sendable`.
		private static func declaration(in line: String) -> (name: String, signature: String, isSendable: Bool)? {
			var declaration = line.drop { $0 == " " || $0 == "\t" }
			var isSendable = false
			while declaration.hasPrefix("@") || declaration.hasPrefix("nonisolated ") {
				guard let space = declaration.firstIndex(of: " ") else { return nil }
				if declaration[..<space] == "@Sendable" {
					isSendable = true
				}
				declaration = declaration[declaration.index(after: space)...]
			}
			guard declaration.hasPrefix("func "), declaration.hasSuffix(" {"), let open = declaration.firstIndex(of: "(") else { return nil }
			let name = String(declaration[declaration.index(declaration.startIndex, offsetBy: "func ".count)..<open])
			return (name, String(declaration[open...]), isSendable)
		}
	}

	private struct PairKey: Hashable {
		let records: Int
		let tree: Int
	}

	private struct Comparison {
		var pending = [(records: Function, tree: Function)]()
		var treeFunctionsByRecordsFunction = [Int: [Function]]()

		mutating func functionsAgree(_ records: Function, _ tree: Function) -> Bool {
			guard records.signature == tree.signature, records.isSendable || !tree.isSendable else { return false }
			return statementsAgree(records.body.statements, in: [records.body] + recordsChain(of: records), tree.body.statements, in: [tree.body] + treeChain(of: tree))
		}

		/// The scopes enclosing each function's body, recorded as each pair is met.
		private var recordsChains = [Int: [Scope]]()
		private var treeChains = [Int: [Scope]]()

		private func recordsChain(of function: Function) -> [Scope] {
			recordsChains[function.identity] ?? []
		}

		private func treeChain(of function: Function) -> [Scope] {
			treeChains[function.identity] ?? []
		}

		mutating func statementsAgree(_ recordsStatements: [String], in recordsScopes: [Scope], _ treeStatements: [String], in treeScopes: [Scope]) -> Bool {
			guard recordsStatements.count == treeStatements.count else { return false }
			for (recordsStatement, treeStatement) in zip(recordsStatements, treeStatements) {
				let recordsTokens = Self.tokens(of: recordsStatement)
				let treeTokens = Self.tokens(of: treeStatement)
				guard recordsTokens.count == treeTokens.count else { return false }
				for (recordsToken, treeToken) in zip(recordsTokens, treeTokens) {
					let recordsFunction = Self.resolved(recordsToken, in: recordsScopes)
					let treeFunction = Self.resolved(treeToken, in: treeScopes)
					switch (recordsFunction, treeFunction) {
					case let (.some(recordsFunction), .some(treeFunction)):
						recordsChains[recordsFunction.function.identity] = recordsFunction.chain
						treeChains[treeFunction.function.identity] = treeFunction.chain
						if !(treeFunctionsByRecordsFunction[recordsFunction.function.identity] ?? []).contains(where: { $0 === treeFunction.function }) {
							treeFunctionsByRecordsFunction[recordsFunction.function.identity, default: []].append(treeFunction.function)
						}
						pending.append((recordsFunction.function, treeFunction.function))
					case (.none, .none):
						guard recordsToken == treeToken else { return false }
					case (.some, .none), (.none, .some):
						return false
					}
				}
			}
			return true
		}

		/// The function `token` names, nearest scope first, with the scopes enclosing its declaration.
		private static func resolved(_ token: String, in scopes: [Scope]) -> (function: Function, chain: [Scope])? {
			guard token.hasPrefix("__safeDI_") else { return nil }
			for index in scopes.indices {
				if let function = scopes[index].functions[token] {
					return (function, Array(scopes[index...]))
				}
			}
			return nil
		}

		/// `statement`'s identifiers, each whole, and each other character on its own.
		private static func tokens(of statement: String) -> [String] {
			var tokens = [String]()
			var identifier = ""
			for character in statement {
				if character.isLetter || character.isNumber || character == "_" {
					identifier.append(character)
				} else {
					if !identifier.isEmpty {
						tokens.append(identifier)
						identifier = ""
					}
					tokens.append(String(character))
				}
			}
			if !identifier.isEmpty {
				tokens.append(identifier)
			}
			return tokens
		}
	}
}
