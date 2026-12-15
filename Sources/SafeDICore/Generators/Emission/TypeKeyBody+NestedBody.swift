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

extension TypeKeyBody {
	/// The statements, unindented, of a function's body whose one statement is `place`, laid out as a root's body is with
	/// `outerDeclarations` declared before it and its functions placed as the path key places a fill's, each in the body
	/// that calls it; `nil` where the layout keeps the path key's body.
	/// - Parameter functionsDeclaredOutside: The functions declared around the body that a place of it closes a cycle on by
	///   name (`TypeKeyLayout.functionsDeclaredOutside`).
	/// - Parameter reenteredCalls: The seam calls a fill's body re-enters, by the name of the call's function
	///   (`TypeKeyLayout.reenteredCalls`).
	/// - Parameter variants: The variants of the per-type plan of the world's cycles that a loop of builders in the body
	///   calls by index (`TypeKeyLayout.variants`).
	static func statements(ofBodyHolding place: GeneratedCode, outerDeclarations: [Property], namesInScope: Set<String>, functionsDeclaredOutside: Set<String> = [], functionNamesCallsReferTo: Set<String> = [], reenteredCalls: [String: AliasPlaceRecord] = [:], variants: [CycleVariantRecord] = []) -> [GeneratedCode]? {
		guard let statements = statements(
			ofRootBody: [.indented(place, by: rootStatementIndentation)],
			outerDeclarations: outerDeclarations,
			namesInScope: namesInScope,
			// As a production root laid out from node records is (`DependencyTreeGenerator+NodeRecords.swift`).
			laysOutEveryLoop: true,
			declaresLoopMembersAsThePathKeyDoes: true,
			nestsFunctionsWhereNoLoopIs: true,
			variants: variants,
			functionsDeclaredOutside: functionsDeclaredOutside,
			functionNamesCallsReferTo: functionNamesCallsReferTo,
			reenteredCalls: reenteredCalls,
		) else { return zzTraceNil(#fileID, #line) }
		// Each statement of a root's body is indented as one (`spelledRootStatements`), and spelled once the layout put the
		// names in its slots.
		var unindented = [GeneratedCode]()
		for statement in statements {
			var lines = [String]()
			for line in GeneratedCodeText.lines(of: statement.spelled()) {
				guard line.isEmpty || line.hasPrefix(rootStatementIndentation) else { return zzTraceNil(#fileID, #line) }
				lines.append(String(line.dropFirst(rootStatementIndentation.count)))
			}
			unindented.append(.text(lines.joined(separator: "\n")))
		}
		return unindented
	}

	/// The statement of a body whose one statement is `place`, unindented, where `place` builds a constant in line with no
	/// function, child, cycle parameter, argument or value of its construction other than its call of its target: spelled as
	/// the layout spells such a statement (`TypeKeyLayout.spelledStatement(_:inClass:at:)`), which reads nothing of the body
	/// for it. `nil` for any other place, which the layout lays out.
	static func statementBuiltInLineReadingNothing(_ place: GeneratedCode) -> GeneratedCode? {
		guard place.isPlaceTheTypeKeyLaysOut,
		      case let .built(record)? = place.placeRecord,
		      !record.hasFunction,
		      !record.declaresOnlyItsFunction,
		      record.children.isEmpty,
		      record.cycleParameters.isEmpty,
		      record.arguments.isEmpty,
		      record.sharingFields == nil,
		      !place.holdsRootFunction
		else { return zzTraceNil(#fileID, #line) }
		return .text(TypeKeyLayout.spelledInlineBinding(of: record, to: TypeKeyLayout.spelledInlineCall(of: record, arguments: "")))
	}

	/// `statements(ofBodyHolding:outerDeclarations:namesInScope:)`, where the root declares at its top every root function
	/// `place` holds, as the path key declares a nested call's: the body leaves each out, and each is returned, as the code
	/// that holds it, for the caller to hand the root (`RootFunctionHoisting.outermostRootFunctions(in:)`).
	static func statementsAndRootFunctions(ofBodyHolding place: GeneratedCode, outerDeclarations: [Property], namesInScope: Set<String>, functionsDeclaredOutside: Set<String> = [], functionNamesCallsReferTo: Set<String> = [], reenteredCalls: [String: AliasPlaceRecord] = [:], variants: [CycleVariantRecord] = []) -> (statements: [GeneratedCode], rootFunctions: [GeneratedCode])? {
		let body: [GeneratedCode] = [.indented(place, by: rootStatementIndentation)]
		let rootFunctionNames = Set(RootFunctionHoisting.names(in: body))
		guard let statements = statements(
			ofRootBody: body,
			outerDeclarations: outerDeclarations,
			namesInScope: namesInScope,
			laysOutEveryLoop: true,
			declaresLoopMembersAsThePathKeyDoes: true,
			nestsFunctionsWhereNoLoopIs: true,
			hoisting: RootFunctionHoisting.Hoisting(rootFunctionNames: rootFunctionNames, declaredNames: rootFunctionNames, declarations: [], body: body),
			variants: variants,
			functionsDeclaredOutside: functionsDeclaredOutside,
			functionNamesCallsReferTo: functionNamesCallsReferTo,
			reenteredCalls: reenteredCalls,
		) else { return zzTraceNil(#fileID, #line) }
		var unindented = [GeneratedCode]()
		for statement in statements {
			guard case let .indented(inner, indentation) = statement.node, indentation == rootStatementIndentation else { return zzTraceNil(#fileID, #line) }
			unindented.append(inner)
		}
		return (unindented, RootFunctionHoisting.outermostRootFunctions(in: body))
	}

	/// The lines of a body's statements (`statements(ofBodyHolding:outerDeclarations:namesInScope:)`). A bridge, until a
	/// dispatcher's case holds an inlined body as code (`ScopeGenerator.FillDispatcher.InlinedFill`), which takes the body's
	/// lines.
	static func lines(of statements: [GeneratedCode]) -> [String] {
		GeneratedCodeText.lines(of: GeneratedCode.lines(statements).spelled())
	}
}
