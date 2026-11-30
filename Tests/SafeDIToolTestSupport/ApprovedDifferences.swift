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
	/// The tree's text is read only to choose among the candidates the records' text itself holds.
	let rewrite: @Sendable (_ nodeRecordsText: String, _ treeText: String) -> String?
}

enum ApprovedDifferences {
	/// Every approved difference the check of node records knows, in the order it applies them. Entry 43 goes first: it
	/// removes a copy only where the tree's text declares no function of the copy's name, which entry 29, renaming the copy
	/// back to the name of the function it copies, would otherwise make it do.
	/// Entry 39 (one builder per mocked type) is not here: its rewrite puts each mocked type's home back from the
	/// `homeClaims` a test records beside its output, reading each home from the emitted file of its type's module, so
	/// `review-expectation-diffs`'s approved file holds it (`restoreHomes`).
	static let all: [ApprovedDifference] = [
		ApprovedDifference(entry: 43, name: "a mock row's function copied for a second call", rewrite: RowCopyRewrite.rewritten),
		ApprovedDifference(entry: 51, name: "a @Sendable function hoisted out of its one @Sendable caller", rewrite: SendableCalleeNestingRewrite.rewritten),
		ApprovedDifference(entry: 13, name: "optional channel, rule A", rewrite: OptionalChannelRewrite.rewritten),
		ApprovedDifference(entry: 28, name: "one function for properties of one type", rewrite: SharedFunctionRewrite.rewritten),
		ApprovedDifference(entry: 29, name: "a function named apart from another body's", rewrite: NameKeptApartRewrite.rewritten),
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

/// Entry 29, a function named apart from another body's function of its name. The type key names every builder function
/// it lays out apart from every other, whatever body declares it, so a function whose name a function of another body
/// already has takes underscores; the tree names each `__safeDI_<label>` and relies on Swift's scopes, where a nested
/// function hides an outer one of its name. The rewrite gives such a function the tree's name back only where no
/// reference to it lies inside a body that declares that name, so the name it takes back hides nothing it reads.
enum NameKeptApartRewrite {
	static func rewritten(_ nodeRecordsText: String, treeText: String) -> String? {
		var code = FunctionText(nodeRecordsText)
		let treeLines = Set(treeText.components(separatedBy: "\n"))
		var renamed = false
		while code.restoreNextNameKeptApart(treeLines: treeLines) {
			renamed = true
		}
		return renamed ? code.text : nil
	}
}

extension FunctionText {
	/// Gives the next function whose name ends in underscores the tree's name without them, where the tree declares a
	/// function of that name at the same line and no reference to the function lies inside a body that declares a
	/// function of that name,
	/// and returns whether it found one.
	mutating func restoreNextNameKeptApart(treeLines: Set<String>) -> Bool {
		let functions = functions
		for function in functions {
			let name = String(function.name.reversed().drop { $0 == "_" }.reversed())
			guard name != function.name, name.hasPrefix("__safeDI_"),
			      treeLines.contains(Self.replacingReferences(to: function.name, with: name, in: lines[function.range.lowerBound]))
			else { continue }
			// A local function is in scope throughout the body that declares it, and a reference reads the nearest declaration of
			// its name: the one whose declaring body, the function enclosing it or the whole text where none does, is the
			// innermost holding the reference.
			func declaringBody(of declaration: Function) -> Range<Int> {
				functions.filter { $0.range.lowerBound < declaration.range.lowerBound && $0.range.upperBound >= declaration.range.upperBound }
					.min { $0.range.count < $1.range.count }?.range ?? lines.indices
			}
			func lies(_ body: Range<Int>, within enclosingBody: Range<Int>) -> Bool {
				enclosingBody.lowerBound <= body.lowerBound && body.upperBound <= enclosingBody.upperBound
			}
			let ownBody = declaringBody(of: function)
			let hidingBodies = functions.filter { $0.name == name }.map(declaringBody(of:))
			// Under the tree's name, the function must be the nearest declaration at each of its references: no body that
			// declares that name lies within its own body and holds a reference, as a function it encloses would hide it there,
			// or one beside it would clash with it. And each reference to the tree's name inside its own body must keep the
			// declaration it reads, one whose body lies within the function's own, or the function, nearer, would take it.
			guard !lines.indices.contains(where: { index in
			      	Self.references(function.name, in: lines[index])
			      		&& (!ownBody.contains(index) || hidingBodies.contains { $0.contains(index) && lies($0, within: ownBody) })
			      }),
			      !lines.indices.contains(where: { index in
			      	ownBody.contains(index)
			      		&& Self.references(name, in: lines[index])
			      		&& !hidingBodies.contains { $0.contains(index) && lies($0, within: ownBody) && $0 != ownBody }
			      })
			else { continue }
			lines = lines.map { Self.replacingReferences(to: function.name, with: name, in: $0) }
			return true
		}
		return false
	}
}

/// Entry 43, a mock row's function copied for a second call. A mock root's clean world lays out each row it takes from
/// the row's own layout, so a row two calls reach can be declared once for each, the second a copy named apart
/// (`__safeDI_t0Builder_`) or for its own label (`__safeDI_t7Builder` beside `__safeDI_t6Builder`); the world built whole
/// shares one function per type key across the calls. Its values are the same, since the copy reads what the function it
/// copies reads. The rewrite removes each function declared in the same scope as an earlier one whose parameters, return
/// type and body are that one's, apart from its name, where the world built whole declares no function of the copy's name,
/// and calls the earlier one wherever the copy was called. The rewritten text must then be the world built whole's byte for
/// byte, so a copy that reads another declaration than the function it copies, a call of a copy the text does not
/// declare, and a copy the world built whole declares too each leave the difference standing; and the clean world's text
/// holds no more lines than the world built whole's and the copies'.
enum RowCopyRewrite {
	static func rewritten(_ cleanText: String, treeText: String) -> String? {
		var code = FunctionText(cleanText)
		var removedLineCount = 0
		while let removed = code.removeNextCopy(treeText: treeText) {
			removedLineCount += removed
		}
		guard removedLineCount > 0,
		      cleanText.components(separatedBy: "\n").count <= treeText.components(separatedBy: "\n").count + removedLineCount
		else { return nil }
		return code.text
	}
}

extension FunctionText {
	/// Removes the next function that copies an earlier one declared in its scope, where `treeText` declares no function
	/// of its name, calls the earlier one in its place, and returns the number of lines removed.
	mutating func removeNextCopy(treeText: String) -> Int? {
		let functions = functions
		// The function whose body declares `function`, or `nil` for the text's own scope.
		func declaringBody(of function: Function) -> Range<Int>? {
			functions.filter { $0.range.lowerBound < function.range.lowerBound && $0.range.upperBound >= function.range.upperBound }
				.min { $0.range.count < $1.range.count }?.range
		}
		// The declaration's lines with its own name taken out, so that two functions are compared apart from their names.
		func linesApartFromName(of function: Function) -> [String] {
			lines[function.range].map { Self.replacingReferences(to: function.name, with: "", in: $0) }
		}
		for (position, copy) in functions.enumerated() where !treeText.contains("func \(copy.name)(") {
			let copiedLines = linesApartFromName(of: copy)
			guard let original = functions[..<position].first(where: { original in
				original.name != copy.name
					&& declaringBody(of: original) == declaringBody(of: copy)
					&& linesApartFromName(of: original) == copiedLines
			})
			else { continue }
			lines.removeSubrange(copy.range)
			lines = lines.map { Self.replacingReferences(to: copy.name, with: original.name, in: $0) }
			return copy.range.count
		}
		return nil
	}
}

/// Entry 51, a `@Sendable` function hoisted out of its one `@Sendable` caller. The type key declares every builder
/// function in the root's body, since Swift 6.2's compile time doubles with each level of nested local functions past
/// about twenty, and marks `@Sendable` a function that a `@Sendable` function calls; a mock root's clean world, laid out by
/// the type key, so declares a row's function that only one `@Sendable` function calls beside it, while the world built
/// whole declares it in its caller's body, as a plain `func`. Its values are the same: the caller calls the same body,
/// and a local function captures what the functions it calls capture. The rewrite nests each `@Sendable nonisolated`
/// function into the `@Sendable nonisolated` function declared after it in its scope that holds every reference to it,
/// where only whole function declarations lie between the two, no name the function reads is declared in its caller or
/// bound in its scope after its caller, and the world built whole declares it nested; it drops the marks, indents it one
/// level and puts it right before its caller's first statement that names it. The rewritten text must then be the world
/// built whole's byte for byte, and the clean world's text holds as many lines as the world built whole's.
enum SendableCalleeNestingRewrite {
	static func rewritten(_ cleanText: String, treeText: String) -> String? {
		var code = FunctionText(cleanText)
		var nested = false
		while code.nestNextHoistedSendableCallee(treeText: treeText) {
			nested = true
		}
		guard nested,
		      cleanText.components(separatedBy: "\n").count == treeText.components(separatedBy: "\n").count
		else { return nil }
		return code.text
	}
}

extension FunctionText {
	/// The mark the type key puts on a function that a `@Sendable` function calls.
	private static let sendableMark = "@Sendable nonisolated "
	/// One level of the generated code's indentation.
	private static let indentationLevel = "    "

	/// Nests the next `@Sendable nonisolated` function that only the `@Sendable nonisolated` function after it in its scope
	/// calls into that function, as the world built whole declares it, and returns whether it found one.
	mutating func nestNextHoistedSendableCallee(treeText: String) -> Bool {
		let functions = functions
		for (position, callee) in functions.enumerated() {
			let indentation = Self.indentation(of: lines[callee.range.lowerBound])
			let signature = lines[callee.range.lowerBound].dropFirst(indentation.count)
			guard signature.hasPrefix(Self.sendableMark) else { continue }
			let nestedSignature = indentation + Self.indentationLevel + String(signature.dropFirst(Self.sendableMark.count))
			guard Self.count(of: nestedSignature, in: treeText) > Self.count(of: nestedSignature, in: text),
			      Self.count(of: String(lines[callee.range.lowerBound]), in: treeText) < Self.count(of: String(lines[callee.range.lowerBound]), in: text)
			else { continue }
			let scope = enclosingBlock(of: callee.range.lowerBound)
			// The caller: the first function after the callee in its scope that names it, with only whole function
			// declarations of the scope between the two.
			var between = callee.range.upperBound
			var caller: Function?
			for candidate in functions[(position + 1)...] where candidate.range.lowerBound >= between {
				guard candidate.range.lowerBound == between, Self.indentation(of: lines[candidate.range.lowerBound]) == indentation else { break }
				if lines[candidate.range].contains(where: { Self.references(callee.name, in: $0) }) {
					caller = candidate
					break
				}
				between = candidate.range.upperBound
			}
			guard let caller,
			      lines[caller.range.lowerBound].dropFirst(indentation.count).hasPrefix(Self.sendableMark),
			      // Every reference to the callee in its scope lies inside its caller.
			      !scope.contains(where: { index in
			      	!callee.range.contains(index) && !caller.range.contains(index) && Self.references(callee.name, in: lines[index])
			      })
			else { continue }
			// The callee reads the same declarations from inside its caller: the caller declares none of the names it reads,
			// and its scope binds none of them after the caller, so the caller captures nothing it did not capture before.
			let readNames = names(readBy: callee)
			let callerBodyIndentation = indentation + Self.indentationLevel
			let namesCallerDeclares = Set(caller.parameters.compactMap { $0.label.split(separator: " ").last.map(String.init) })
				.union(lines[caller.range.dropFirst().dropLast()].compactMap { Self.declaredName(of: $0, indentation: callerBodyIndentation) })
			let namesBoundAfterCaller = Set(lines[caller.range.upperBound..<scope.upperBound].compactMap { Self.declaredName(of: $0, indentation: indentation) })
			guard readNames.isDisjoint(with: namesCallerDeclares), readNames.isDisjoint(with: namesBoundAfterCaller),
			      let firstReference = caller.range.dropFirst().first(where: { Self.references(callee.name, in: lines[$0]) }),
			      // The statement of the caller's body that holds the first reference.
			      let firstUse = lines[..<(firstReference + 1)].lastIndex(where: { Self.indentation(of: $0) == callerBodyIndentation }),
			      firstUse > caller.range.lowerBound
			else { continue }
			var calleeLines = lines[callee.range].map { $0.isEmpty ? $0 : Self.indentationLevel + $0 }
			calleeLines[0] = nestedSignature
			lines.insert(contentsOf: calleeLines, at: firstUse)
			lines.removeSubrange(callee.range)
			return true
		}
		return false
	}

	/// The lines of the block that holds the line at `index`: from the line after the nearest line above it that is
	/// indented less, up to the first line below it that is indented less.
	private func enclosingBlock(of index: Int) -> Range<Int> {
		let indentation = Self.indentation(of: lines[index]).count
		let start = lines[..<index].lastIndex { !$0.isEmpty && Self.indentation(of: $0).count < indentation }.map { $0 + 1 } ?? lines.startIndex
		let end = lines[index...].firstIndex { !$0.isEmpty && Self.indentation(of: $0).count < indentation } ?? lines.endIndex
		return start..<end
	}

	/// The identifiers the function's body names outside comments and after no `.`, less those its parameters and its
	/// body bind: every name it can read from outside it, and some it cannot, which only makes the rewrite refuse more.
	private func names(readBy function: Function) -> Set<String> {
		var names = Set<String>()
		var bound = Set(function.parameters.compactMap { $0.label.split(separator: " ").last.map(String.init) })
		for line in lines[function.range.dropFirst().dropLast()] {
			let code = line.range(of: "//").map { line[..<$0.lowerBound] } ?? line[...]
			var identifier = ""
			var previous: Character = " "
			var afterDot = false
			for character in code + " " {
				if Self.isIdentifierCharacter(character) {
					if identifier.isEmpty {
						afterDot = previous == "."
					}
					identifier.append(character)
				} else {
					if !identifier.isEmpty, !afterDot, !(identifier.first?.isNumber ?? false) {
						names.insert(identifier)
					}
					identifier = ""
				}
				previous = character
			}
			for marker in ["let ", "var "] {
				var searchStart = code.startIndex
				while let range = code.range(of: marker, range: searchStart..<code.endIndex) {
					let name = code[range.upperBound...].prefix { Self.isIdentifierCharacter($0) }
					if !name.isEmpty {
						bound.insert(String(name))
					}
					searchStart = range.upperBound
				}
			}
		}
		return names.subtracting(bound)
	}

	/// The name a `let`, `var` or function declared at `indentation` binds, or `nil` for any other line.
	private static func declaredName(of line: String, indentation: String) -> String? {
		guard line.hasPrefix(indentation), self.indentation(of: line).count == indentation.count else { return nil }
		var statement = line.dropFirst(indentation.count)
		if statement.hasPrefix(sendableMark) {
			statement = statement.dropFirst(sendableMark.count)
		}
		for keyword in ["let ", "var ", "func "] where statement.hasPrefix(keyword) {
			let name = statement.dropFirst(keyword.count).prefix { isIdentifierCharacter($0) }
			return name.isEmpty ? nil : String(name)
		}
		return nil
	}

	private static func indentation(of line: some StringProtocol) -> String {
		String(line.prefix { $0 == " " })
	}

	/// The number of lines of `text` that are `line`.
	private static func count(of line: String, in text: String) -> Int {
		text.components(separatedBy: "\n").count { $0 == line }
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
