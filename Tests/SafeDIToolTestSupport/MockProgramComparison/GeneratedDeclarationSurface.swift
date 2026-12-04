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


import SwiftParser
import SwiftSyntax

/// What code outside a module's generated code relies on, compared declaration by declaration with another release's output
/// of the same module, so that a change to it is reported where the values every run builds stay the same: the
/// declarations user code can reach, with their access, attributes, isolation and signatures, the attributes and capture
/// lists of the functions and closures in their bodies, and the imports. A `__safeDI_` declaration is reached only by
/// generated code, and is compared only where another module's generated code can call it (it is `public`, `package` or
/// `open`); a `private` or `fileprivate` declaration is never compared. Formatting, comments and bodies are not compared.
public enum GeneratedDeclarationSurface {
	/// Each compared declaration's surface, by its path: the `#if` clauses and types around it, its kind, and its name with
	/// its argument labels. A path declared more than once holds each distinct surface once, sorted: how many extension
	/// blocks of one type the output writes is its own to choose.
	public static func surfaces(of source: String) -> [String: [String]] {
		var surfaces = [String: [String]]()
		collect(Parser.parse(source: source).statements.compactMap { $0.item.as(DeclSyntax.self) }, path: "", into: &surfaces)
		return surfaces.mapValues { Set($0).sorted() }
	}

	/// Each difference between two outputs of one module, in path order: a declaration only one declares, or one whose
	/// surface differs. Empty where callers see the same declarations.
	public static func differences(records: String, walk: String) -> [String] {
		let recordsSurfaces = surfaces(of: records)
		let walkSurfaces = surfaces(of: walk)
		var differences = [String]()
		for path in Set(recordsSurfaces.keys).union(walkSurfaces.keys).sorted() {
			switch (recordsSurfaces[path], walkSurfaces[path]) {
			case let (recordsSurface?, walkSurface?):
				if recordsSurface != walkSurface {
					differences.append("\(path): the records declare \(recordsSurface.joined(separator: " ; ")) against \(walkSurface.joined(separator: " ; "))")
				}
			case (_?, nil):
				differences.append("only the records declare \(path)")
			case (nil, _?), (nil, nil):
				differences.append("only the walk declares \(path)")
			}
		}
		return differences
	}

	private static func collect(_ declarations: [DeclSyntax], path: String, into surfaces: inout [String: [String]]) {
		for declaration in declarations {
			collect(declaration, path: path, into: &surfaces)
		}
	}

	private static func collect(_ declaration: DeclSyntax, path: String, into surfaces: inout [String: [String]]) {
		if let importDeclaration = declaration.as(ImportDeclSyntax.self) {
			surfaces["\(path)import \(tokens(of: importDeclaration.path))", default: []].append(tokens(of: importDeclaration))
		} else if let conditional = declaration.as(IfConfigDeclSyntax.self) {
			for clause in conditional.clauses {
				let clausePath = "\(path)\(clause.poundKeyword.text) \(clause.condition.map(tokens(of:)) ?? "") / "
				switch clause.elements {
				case let .decls(members)?:
					collect(members.map(\.decl), path: clausePath, into: &surfaces)
				case let .statements(statements)?:
					collect(statements.compactMap { $0.item.as(DeclSyntax.self) }, path: clausePath, into: &surfaces)
				case .switchCases?, .attributes?, .postfixExpression?, .none:
					break
				}
			}
		} else if let modifiers = declaration.asProtocol(WithModifiersSyntax.self)?.modifiers, isPrivate(modifiers) {
			return
		} else if let extensionDeclaration = declaration.as(ExtensionDeclSyntax.self) {
			let extensionPath = "\(path)extension \(tokens(of: extensionDeclaration.extendedType))\(extensionDeclaration.genericWhereClause.map { " " + tokens(of: $0) } ?? "") / "
			surfaces[extensionPath, default: []].append(header(of: extensionDeclaration, before: extensionDeclaration.memberBlock))
			collect(extensionDeclaration.memberBlock.members.map(\.decl), path: extensionPath, into: &surfaces)
		} else if let group = declaration.asProtocol(DeclGroupSyntax.self), let name = typeName(of: declaration) {
			guard isReached(name: name, modifiers: group.modifiers) else { return }
			let typePath = "\(path)\(name) / "
			surfaces[typePath, default: []].append(header(of: declaration, before: group.memberBlock))
			collect(group.memberBlock.members.map(\.decl), path: typePath, into: &surfaces)
		} else if let function = declaration.as(FunctionDeclSyntax.self) {
			guard isReached(name: function.name.text, modifiers: function.modifiers) else { return }
			let labels = function.signature.parameterClause.parameters.map { "\($0.firstName.text):" }.joined()
			surfaces["\(path)func \(function.name.text)(\(labels))", default: []].append(tokens(of: function.with(\.body, nil)) + isolation(of: function.body))
		} else if let initializer = declaration.as(InitializerDeclSyntax.self) {
			let labels = initializer.signature.parameterClause.parameters.map { "\($0.firstName.text):" }.joined()
			guard !labels.hasPrefix("__safeDI_") || isReached(name: "__safeDI_", modifiers: initializer.modifiers) else { return }
			surfaces["\(path)init(\(labels))", default: []].append(tokens(of: initializer.with(\.body, nil)) + isolation(of: initializer.body))
		} else if let variable = declaration.as(VariableDeclSyntax.self) {
			for binding in variable.bindings {
				let name = tokens(of: binding.pattern)
				guard isReached(name: name, modifiers: variable.modifiers) else { continue }
				let declared = variable.with(\.bindings, PatternBindingListSyntax([binding.with(\.accessorBlock, nil).with(\.trailingComma, nil)]))
				surfaces["\(path)var \(name)", default: []].append(tokens(of: declared))
			}
		} else if let alias = declaration.as(TypeAliasDeclSyntax.self) {
			guard isReached(name: alias.name.text, modifiers: alias.modifiers) else { return }
			surfaces["\(path)typealias \(alias.name.text)", default: []].append(tokens(of: alias))
		} else {
			surfaces["\(path)\(declaration.kind)", default: []].append(tokens(of: declaration))
		}
	}

	/// The name of a type declaration, or `nil` for another group (a protocol's is its name too).
	private static func typeName(of declaration: DeclSyntax) -> String? {
		if let structure = declaration.as(StructDeclSyntax.self) {
			"struct \(structure.name.text)"
		} else if let classDeclaration = declaration.as(ClassDeclSyntax.self) {
			"class \(classDeclaration.name.text)"
		} else if let enumeration = declaration.as(EnumDeclSyntax.self) {
			"enum \(enumeration.name.text)"
		} else if let actor = declaration.as(ActorDeclSyntax.self) {
			"actor \(actor.name.text)"
		} else if let protocolDeclaration = declaration.as(ProtocolDeclSyntax.self) {
			"protocol \(protocolDeclaration.name.text)"
		} else {
			nil
		}
	}

	private static func isPrivate(_ modifiers: DeclModifierListSyntax) -> Bool {
		modifiers.contains { [.keyword(.private), .keyword(.fileprivate)].contains($0.name.tokenKind) && $0.detail == nil }
	}

	/// Whether code outside the generated code can reach a declaration named `name`: anything not `__safeDI_`, and a
	/// `__safeDI_` declaration another module's generated code can call.
	private static func isReached(name: String, modifiers: DeclModifierListSyntax) -> Bool {
		let bareName = name.split(separator: " ").last.map(String.init) ?? name
		return !bareName.hasPrefix("__safeDI_") || modifiers.contains { [.keyword(.public), .keyword(.package), .keyword(.open)].contains($0.name.tokenKind) }
	}

	/// The attributes, modifiers, capture lists and effects of the functions and closures a body declares, each once, sorted:
	/// what decides where and how they run. A function or closure with none of them is left out, since generated bodies may
	/// declare any number of plain ones.
	private static func isolation(of body: CodeBlockSyntax?) -> String {
		guard let body else { return "" }
		final class Visitor: SyntaxVisitor {
			var shapes = Set<String>()

			override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
				let tokens = GeneratedDeclarationSurface.tokens(of:)
				let shape = [tokens(Syntax(node.attributes)), tokens(Syntax(node.modifiers)), node.signature.effectSpecifiers.map { tokens(Syntax($0)) } ?? ""].filter { !$0.isEmpty }
				if !shape.isEmpty {
					shapes.insert("func " + shape.joined(separator: " "))
				}
				return .visitChildren
			}

			override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind {
				let tokens = GeneratedDeclarationSurface.tokens(of:)
				let signature = node.signature
				let captures = signature?.capture?.items.map { item in item.specifier.map { tokens(Syntax($0)) } ?? "strong" }.joined(separator: ",")
				let shape = [signature.map { tokens(Syntax($0.attributes)) } ?? "", captures.map { "[\($0)]" } ?? "", signature?.effectSpecifiers.map { tokens(Syntax($0)) } ?? ""].filter { !$0.isEmpty }
				if !shape.isEmpty {
					shapes.insert("closure " + shape.joined(separator: " "))
				}
				return .visitChildren
			}
		}
		let visitor = Visitor(viewMode: .sourceAccurate)
		visitor.walk(body)
		return visitor.shapes.isEmpty ? "" : " { " + visitor.shapes.sorted().joined(separator: " ; ") + " }"
	}

	/// A declaration's tokens before its member block, one space apart.
	private static func header(of declaration: some SyntaxProtocol, before memberBlock: MemberBlockSyntax) -> String {
		spelled(declaration.tokens(viewMode: .sourceAccurate).prefix { $0.position < memberBlock.position })
	}

	/// A node's tokens, one space apart: its text without comments or formatting.
	fileprivate static func tokens(of node: Syntax) -> String {
		spelled(node.tokens(viewMode: .sourceAccurate))
	}

	private static func tokens(of node: some SyntaxProtocol) -> String {
		spelled(node.tokens(viewMode: .sourceAccurate))
	}

	/// Tokens one space apart, an attribute's `@` joined to its name.
	private static func spelled(_ tokens: some Sequence<TokenSyntax>) -> String {
		var text = ""
		for token in tokens {
			if !text.isEmpty, !text.hasSuffix("@") {
				text += " "
			}
			text += token.text
		}
		return text
	}
}
