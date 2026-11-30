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
	/// Every approved difference the check of node records knows, in the order it applies them. Entry 43 goes first: it
	/// removes a copy only where the tree's text declares no function of the copy's name, which entry 29, renaming the copy
	/// back to the name of the function it copies, would otherwise make it do.
	/// Entry 39 (one builder per mocked type) is not here: its rewrite puts each mocked type's home back from the
	/// `homeClaims` a test records beside its output, reading each home from the emitted file of its type's module, so
	/// `review-expectation-diffs`'s approved file holds it (`restoreHomes`).
	static let all: [ApprovedDifference] = [
		ApprovedDifference(entry: 43, name: "a mock row's function copied for a second call", rewrite: RowCopyRewrite.rewritten),
		ApprovedDifference(entry: 51, name: "a @Sendable function hoisted out of its one @Sendable caller", rewrite: SendableCalleeNestingRewrite.rewritten),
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
		// Once the text is the tree's, every difference it held is accounted for, and a later entry has nothing to rewrite.
		for difference in differences where text != treeText {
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
		var movedLabels = Set<String>()
		while let move = code.nextMove(treeText: treeText) {
			code.makeOptional(move.label, wrapperType: move.wrapperType, inFunctionNamed: move.target)
			code.retargetCalls(of: move.source, passingNilFor: move.label, to: move.target)
			removedCalls.append(move.source)
			movedLabels.insert(move.label)
		}
		guard !removedCalls.isEmpty else { return nil }
		// A function of the declared form is removed only where a function that stays builds what it builds, reading the
		// moved label through the optional wrapper's instance: a body that drops a read, passes `nil` or another value, or
		// swaps two arguments is another program, which no entry approves
		// (`rewrite_returnsNil_whenFunctionOfDeclaredFormBuildsOtherwiseThanTheWrappers`).
		guard let removedNames = code.removeFunctionsNothingReferences(startingFrom: removedCalls, whoseBodiesEqualFunctionsThatStayReadingInstancesOf: movedLabels) else { return nil }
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

	/// Removes functions as `removeFunctionsNothingReferences(startingFrom:)` does, each only where a function that stays,
	/// of its name apart from trailing underscores, has its body once each read of the instance of an optional wrapper
	/// labeled one of `labels` (`label?.instance`) is read as the label and each function is named without its trailing
	/// underscores. Returns `nil`, removing nothing more, where a function to remove has no such function.
	mutating func removeFunctionsNothingReferences(startingFrom names: [String], whoseBodiesEqualFunctionsThatStayReadingInstancesOf labels: Set<String>) -> [String]? {
		var pending = names
		var removed = [String]()
		while let name = pending.popLast() {
			let functions = functions
			guard let function = functions.first(where: { $0.name == name }),
			      !lines.indices.contains(where: { !function.range.contains($0) && Self.references(name, in: lines[$0]) })
			else { continue }
			let stems = functions.reduce(into: [String: String]()) { $0[$1.name] = Self.stem(of: $1.name) }
			let currentLines = lines
			let comparedBody = { (function: Function) -> [String] in
				currentLines[function.range.dropFirst()].map { line in
					let readingLabels = labels.sorted().reduce(line) { Self.replacingReferences(to: "\($1)?.instance", with: $1, in: $0) }
					return Self.renaming(stems, in: String(readingLabels.drop { $0 == " " }))
				}
			}
			let body = comparedBody(function)
			guard functions.contains(where: { $0.name != name && Self.stem(of: $0.name) == Self.stem(of: name) && comparedBody($0) == body }) else { return nil }
			let declaration = lines[function.range]
			pending += functions.map(\.name).filter { other in other != name && declaration.contains { Self.references(other, in: $0) } }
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
/// the tree's but for where it declares its functions and what they take, and the rewrite returns the tree's text. Since
/// flattening empties every argument list, each call in either text, its functions named apart, must also hand each
/// parameter its own name (`RenameByTypeRewrite.handsEachParameterItsOwnName(_:orNil:besideText:)`): the value the tree's
/// nested copy captures under that label. A text that declares no fill's dispatcher is never rewritten.
enum FilledCallFunctionsRewrite {
	static func rewritten(_ nodeRecordsText: String, treeText: String) -> String? {
		guard holdsAFilledCall(nodeRecordsText),
		      FlattenedFunctionText(nodeRecordsText) == FlattenedFunctionText(treeText),
		      RenameByTypeRewrite.handsEachParameterItsOwnName(RenameByTypeRewrite.withEachDeclarationNamedApart(nodeRecordsText), besideText: treeText),
		      RenameByTypeRewrite.handsEachParameterItsOwnName(RenameByTypeRewrite.withEachDeclarationNamedApart(treeText), orNil: true, besideText: nodeRecordsText)
		else { return nil }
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
/// is named for its body (`RenameByTypeRewrite.declaresTheTreesFunctions(_:treeText:)`), each with the parameters the
/// tree's takes (`declarationSignatures(in:)`): naming functions for their bodies folds a forwarded parameter into its
/// wrapper's call, which leaves its type unread.
enum ShadowedBuilderRewrite {
	static func rewritten(_ nodeRecordsText: String, treeText: String) -> String? {
		guard declaresANameApartThatTheTreeShadows(nodeRecordsText, treeText: treeText),
		      declarationSignatures(in: nodeRecordsText) == declarationSignatures(in: treeText),
		      RenameByTypeRewrite.declaresTheTreesFunctions(nodeRecordsText, treeText: treeText)
		else { return nil }
		return treeText
	}

	/// The declaration line of each function `text` declares, without its indentation and with each generated name
	/// written alike, in sorted order: what each function takes and returns, wherever it is declared and whatever its name.
	static func declarationSignatures(in text: String) -> [String] {
		text.components(separatedBy: "\n")
			.filter { FlattenedFunctionText.declaredName(in: $0) != nil }
			.map { String($0.drop { $0 == " " }).replacingOccurrences(of: "__safeDI_[A-Za-z0-9_]*", with: "__safeDI_", options: .regularExpression) }
			.sorted()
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
		let nodeRecordsNamedApart = withNilSpecialized(withEachDeclarationNamedApart(nodeRecordsText))
		let treeNamedApart = withEachDeclarationNamedApart(treeText)
		// Flattening empties every call's arguments, so each call must hand what the tree's nested copy reads in its place:
		// each parameter, in order, under its own name, the declaration nearest the call.
		guard handsEachParameterItsOwnName(nodeRecordsNamedApart, besideText: treeText), handsEachParameterItsOwnName(treeNamedApart, orNil: true, besideText: nodeRecordsText), declaresEachParameterOfTheTypeItIsHanded(nodeRecordsNamedApart) else { return false }
		// A call both texts make passing `nil` is made a call of a copy in both, so a function both share stays alike.
		let nodeRecordsFunctions = FlattenedFunctionText(nodeRecordsNamedApart)
		let treeFunctions = FlattenedFunctionText(withNilSpecialized(treeNamedApart))
		// One round for each function a call can stand on, the same for both texts: a name stands for a body, its calls' names
		// among it, once every function it calls was named.
		let rounds = max(nodeRecordsFunctions.functions.count, treeFunctions.functions.count) + 1
		return areNamedAlikeByContent(nodeRecordsFunctions, treeFunctions, rounds: rounds)
	}

	/// Whether `lhs` and `rhs` are equal once named by content for `rounds` rounds (`namedByContent(_:rounds:)`). Each round
	/// only splits the functions that share a name, so once a round splits none in either text, every later round renames
	/// both alike, and the rounds end there.
	static func areNamedAlikeByContent(_ lhs: FlattenedFunctionText, _ rhs: FlattenedFunctionText, rounds: Int) -> Bool {
		var left = ContentNaming(lhs)
		var right = ContentNaming(rhs)
		for _ in 0..<rounds {
			let leftSplits = left.nameOnce()
			let rightSplits = right.nameOnce()
			guard leftSplits || rightSplits else { break }
		}
		return left.named == right.named
	}

	/// Whether each call in `text`, whose functions are named apart, of a function `text` declares hands exactly the
	/// function's parameters, in order, each as `label: label`: the value a copy nested at the call would read under that
	/// label, the declaration nearest the call. With `orNil`, a parameter may be handed `nil` instead, as the tree hands an
	/// optional channel's function (entry 13). A builder's closure may hand a forwarded value as its parameter's member
	/// of the label (`x: $0.x`), or as the parameter itself (`x: $0`) where `otherText` hands it so too. A call `otherText`
	/// makes with the same name and the same arguments, such as a carrier's call of a seam's builder, is the same on both
	/// sides. A dropped, extra, swapped or other value is a call whose value the flattened comparison,
	/// which empties every argument list, would not see.
	static func handsEachParameterItsOwnName(_ text: String, orNil: Bool = false, besideText otherText: String) -> Bool {
		let lines = text.components(separatedBy: "\n")
		// The calls `otherText` makes: a declaration spells its parameters, never what a call hands.
		let otherLines = otherText.components(separatedBy: "\n")
		let otherCalls = otherLines.filter { FlattenedFunctionText.declaredName(in: $0) == nil }.joined(separator: "\n")
		// The parameters each function of `otherText` declares, for a call both texts make.
		var otherParametersByName = [String: Set<[String]>]()
		for line in otherLines {
			guard let name = FlattenedFunctionText.declaredName(in: line), let parameters = argumentList(following: name, in: line) else { continue }
			otherParametersByName[name, default: []].insert(parameters)
		}
		var labelsByName = [String: [String]]()
		var parametersByName = [String: [String]]()
		for line in lines {
			guard let name = FlattenedFunctionText.declaredName(in: line), let arguments = argumentList(following: name, in: line) else { continue }
			// A label spelled as a keyword is escaped where it is declared and where it is read, never where it is handed.
			labelsByName[name] = arguments.map { String($0.prefix { $0 != ":" }).replacingOccurrences(of: "`", with: "") }
			parametersByName[name] = arguments
		}
		for line in lines {
			let declared = FlattenedFunctionText.declaredName(in: line)
			for (name, labels) in labelsByName where name != declared && line.contains(name + "(") {
				var searchStart = line.startIndex
				while let range = line.range(of: name + "(", range: searchStart..<line.endIndex) {
					searchStart = range.upperBound
					let before: Character? = range.lowerBound == line.startIndex ? nil : line[line.index(before: range.lowerBound)]
					guard before.map(isIdentifierCharacter) != true else { continue }
					guard let arguments = argumentList(following: name, in: String(line[range.lowerBound...])), arguments.count == labels.count else { return false }
					// A call `otherText` makes too, with the same arguments, of a function it declares with the same parameters, hands
					// the same values on both sides.
					let spelledName = name.replacingOccurrences(of: "__declaration[0-9]+(__nil[0-9]+)?$", with: "", options: .regularExpression)
					guard !otherCalls.contains(spelledName + "(" + arguments.joined(separator: ", ") + ")") || otherParametersByName[spelledName]?.contains(parametersByName[name] ?? []) != true else { continue }
					for (argument, label) in zip(arguments, labels) where !isHanded(argument.replacingOccurrences(of: "`", with: ""), itsOwnName: label, orNil: orNil, besideText: otherText) {
						return false
					}
				}
			}
		}
		return true
	}

	/// Whether each parameter a function in `text`, whose functions are named apart, declares is of the type of the value
	/// each call hands it under its own name: the declaration of the label nearest the call, a `let` that spells its type
	/// or builds it (`let x = X()`), or a parameter of a function that holds the call. Flattening empties every parameter
	/// list, so a parameter of another type would otherwise read equal. A parameter may be the optional of the value's type.
	/// A value whose type the text does not spell, such as a closure's `$0`, is left to the other checks.
	static func declaresEachParameterOfTheTypeItIsHanded(_ text: String) -> Bool {
		let lines = text.components(separatedBy: "\n")
		var typesByName = [String: [String: String]]()
		for line in lines {
			guard let name = FlattenedFunctionText.declaredName(in: line), let parameters = argumentList(following: name, in: line) else { continue }
			typesByName[name] = Dictionary(parameters.compactMap(labelAndType(ofParameter:)), uniquingKeysWith: { first, _ in first })
		}
		for (index, line) in lines.enumerated() where FlattenedFunctionText.declaredName(in: line) == nil {
			for (name, types) in typesByName where line.contains(name + "(") {
				var searchStart = line.startIndex
				while let range = line.range(of: name + "(", range: searchStart..<line.endIndex) {
					searchStart = range.upperBound
					let before: Character? = range.lowerBound == line.startIndex ? nil : line[line.index(before: range.lowerBound)]
					guard before.map(isIdentifierCharacter) != true, let arguments = argumentList(following: name, in: String(line[range.lowerBound...])) else { continue }
					for argument in arguments {
						let parts = argument.replacingOccurrences(of: "`", with: "").components(separatedBy: ": ")
						guard parts.count == 2, parts[0] == parts[1], let declaredType = types[parts[0]], let handedType = type(of: parts[0], before: index, in: lines) else { continue }
						// A parameter may take the value as an optional, which holds the same value.
						guard handedType == declaredType || handedType + "?" == declaredType else { return false }
					}
				}
			}
		}
		return true
	}

	/// The label and type of a declared parameter, `label: Type`, its type without `@escaping`.
	private static func labelAndType(ofParameter parameter: String) -> (String, String)? {
		guard let colon = parameter.range(of: ": ") else { return nil }
		let label = parameter[..<colon.lowerBound].replacingOccurrences(of: "`", with: "")
		guard !label.contains(" ") else { return nil }
		return (label, parameter[colon.upperBound...].replacingOccurrences(of: "@escaping ", with: "").trimmingCharacters(in: .whitespaces))
	}

	/// The type of `label` as the declaration nearest line `index` of `lines` spells it, or `nil` where the nearest
	/// declaration does not spell it.
	private static func type(of label: String, before index: Int, in lines: [String]) -> String? {
		var visible = lines[index].prefix { $0 == " " }.count
		for line in lines[..<index].reversed() {
			let indentation = line.prefix { $0 == " " }.count
			guard indentation <= visible, !line.trimmingCharacters(in: .whitespaces).isEmpty else { continue }
			let statement = line.dropFirst(indentation)
			if indentation < visible {
				visible = indentation
				// The body this line opens holds the line asked about: a function's parameters are declared in it.
				if let name = FlattenedFunctionText.declaredName(in: line), let parameters = argumentList(following: name, in: line),
				   let declared = parameters.compactMap(labelAndType(ofParameter:)).first(where: { $0.0 == label })
				{
					return declared.1
				}
				continue
			}
			if statement.hasPrefix("let \(label): "), let equals = statement.range(of: " = ") {
				return String(statement[statement.index(statement.startIndex, offsetBy: "let \(label): ".count)..<equals.lowerBound])
			}
			if statement.hasPrefix("let \(label) = ") {
				// `let x = X()` builds an `X`; any other value's type is not spelled.
				let value = statement.dropFirst("let \(label) = ".count)
				let typeName = value.prefix { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "." }
				return typeName.first?.isUppercase == true && value.dropFirst(typeName.count).hasPrefix("(") ? String(typeName) : nil
			}
		}
		return nil
	}

	/// Whether `argument` hands the parameter `label` what a copy nested at the call would read under it
	/// (`handsEachParameterItsOwnName(_:orNil:besideText:)`).
	private static func isHanded(_ argument: String, itsOwnName label: String, orNil: Bool, besideText otherText: String) -> Bool {
		if argument == "\(label): \(label)" || argument == "\(label): $0.\(label)" {
			true
		} else if orNil, argument == "\(label): nil" {
			true
		} else {
			argument == "\(label): $0" && otherText.contains(argument)
		}
	}

	private static func isIdentifierCharacter(_ character: Character) -> Bool {
		character.isLetter || character.isNumber || character == "_"
	}

	/// The arguments, or parameters, of the first `name(` in `line`, split at its top-level commas.
	private static func argumentList(following name: String, in line: String) -> [String]? {
		guard let range = line.range(of: name + "(") else { return nil }
		var arguments = [String]()
		var depth = 0
		var current = ""
		for character in line[range.upperBound...] {
			switch character {
			case "(", "<", "[":
				depth += 1
				current.append(character)
			case ")" where depth == 0:
				let last = current.trimmingCharacters(in: .whitespaces)
				if !last.isEmpty {
					arguments.append(last)
				}
				return arguments
			case ">" where current.last == "-":
				// An arrow of a function type closes nothing.
				current.append(character)
			case ")", ">", "]":
				depth -= 1
				current.append(character)
			case "," where depth == 0:
				arguments.append(current.trimmingCharacters(in: .whitespaces))
				current = ""
			default:
				current.append(character)
			}
		}
		return nil
	}

	/// `text`'s distinct functions and remainder with each function named for what it declares, so that functions of one
	/// body are one, as properties of one type share the first property's function (entry 28) where the type key lays the
	/// root out. Every function starts with one name, and each of `rounds` rounds names a function for its bodies as the last
	/// round named the functions they call; a name that came from the text's own spelling would stay in the name of a
	/// function that calls itself, or two that call each other, whatever the rounds.
	static func namedByContent(_ text: FlattenedFunctionText, rounds: Int) -> (functions: [[String]], remainder: [String]) {
		var naming = ContentNaming(text)
		for _ in 0..<rounds {
			naming.nameOnce()
		}
		return naming.named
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
			// The copy reads `nil` for each label it was handed `nil` for, so it takes no parameter of it.
			if let parameters = argumentList(following: copyName, in: copy[0]) {
				let kept = parameters.filter { !call.call.nilLabels.contains(String($0.prefix { $0 != ":" })) }
				copy[0] = copy[0].replacingOccurrences(of: copyName + "(" + parameters.joined(separator: ", ") + ")", with: copyName + "(" + kept.joined(separator: ", ") + ")")
			}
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

/// A text's functions named round by round for what they declare (`RenameByTypeRewrite.namedByContent(_:rounds:)`).
struct ContentNaming {
	init(_ text: FlattenedFunctionText) {
		self.text = text
		let names = text.functions.compactMap { $0.first.flatMap(FlattenedFunctionText.declaredName(in:)) }
		self.names = names.count == text.functions.count ? names : nil
		// A name declared again in another scope, or as the `@Sendable` copy, is named for every body it declares.
		bodies = names.indices.map { index in
			[text.functions[index][0].replacingOccurrences(of: "@Sendable nonisolated ", with: "").replacingOccurrences(of: "func " + names[index] + "(", with: "func (")] + text.functions[index].dropFirst()
		}
		nameByOld = Dictionary(names.map { ($0, "__content") }, uniquingKeysWith: { first, _ in first })
		distinctNameCount = 1
		spelledNames = Set(names).filter { name in name.contains { !($0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_")) } }.sorted { ($0.count, $1) > ($1.count, $0) }
	}

	/// The text's distinct functions and remainder under the names the rounds so far gave; the text itself where a
	/// function declares no name.
	var named: (functions: [[String]], remainder: [String]) {
		guard names != nil else { return (text.functions, text.remainder) }
		var functions = [[String]]()
		for function in text.functions.map({ $0.map(renamed) }).sorted(by: { $0.lexicographicallyPrecedes($1) }) where functions.last != function {
			functions.append(function)
		}
		return (functions, text.remainder.map(renamed))
	}

	/// Names each function for its bodies as the last round named the functions they call, and returns whether the round
	/// split functions that shared a name.
	@discardableResult
	mutating func nameOnce() -> Bool {
		guard let names else { return false }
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
		let count = Set(next.values).count
		defer { distinctNameCount = count }
		return count != distinctNameCount
	}

	private let text: FlattenedFunctionText
	private let names: [String]?
	private let bodies: [[String]]
	private var nameByOld: [String: String]
	private var distinctNameCount: Int

	/// The names the rounds rename that are not one identifier, such as a generic function's `f<T>__declaration3`, longest
	/// first, then by name.
	private let spelledNames: [String]

	/// `line` with each name the rounds named spelled with its new name: each identifier is looked up once, so a new name
	/// is never renamed again, after the names that are not one identifier are replaced whole.
	private func renamed(_ line: String) -> String {
		var line = line
		for name in spelledNames where line.contains(name) {
			line = line.replacingOccurrences(of: "(?<![A-Za-z0-9_])" + NSRegularExpression.escapedPattern(for: name) + "(?![A-Za-z0-9_])", with: nameByOld[name] ?? name, options: .regularExpression)
		}
		var result = ""
		var identifier = ""
		for character in line {
			if character.isASCII, character.isLetter || character.isNumber || character == "_" {
				identifier.append(character)
			} else {
				result += nameByOld[identifier] ?? identifier
				identifier = ""
				result.append(character)
			}
		}
		return result + (nameByOld[identifier] ?? identifier)
	}
}
