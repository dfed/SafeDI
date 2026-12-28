import SwiftParser
import SwiftSyntax

/// The forms a piece of code is written in: its statements, calls, closures and declarations with every name of the app taken out.
///
/// An app whose generated code holds a form that no really run app has shown may be read wrongly without anyone noticing, so such rows are marked.
struct Forms {
	/// Each form with the first code that has it.
	private(set) var found: [String: String] = [:]
	private let names: Set<String>
	private var words: [String: String] = [:]

	init(_ sources: [ModuleSource]) {
		var names: Set<String> = []
		for source in sources {
			names.insert(Self.lowered(source.name))
			for token in Parser.parse(source: source.written).tokens(viewMode: .sourceAccurate) {
				if case let .identifier(name) = token.tokenKind {
					names.insert(Self.lowered(name))
				}
			}
		}
		self.names = names.subtracting(Program.wrappers.map(Self.lowered)).subtracting(["map", "flatMap", "instance", "init", "self", "instantiate", "mock"])
		for source in sources {
			_ = form(Syntax(Parser.parse(source: source.generated)))
		}
	}

	private static func lowered(_ name: String) -> String {
		name.prefix(1).lowercased() + name.dropFirst()
	}

	/// `#` for a name that the app has a part in, such as `__safeDI_page_RowBuilder`.
	private mutating func word(_ name: String) -> String {
		if let known = words[name] {
			return known
		}
		if names.contains(Self.lowered(name)) {
			words[name] = "#"
			return "#"
		}
		var parts: [String] = []
		for part in name.split(separator: "_", omittingEmptySubsequences: false).map(String.init) {
			var short = part
			if part.count == 16, part.allSatisfy(\.isHexDigit) {
				short = "H"
			} else if names.contains(Self.lowered(part)) {
				short = "#"
			} else {
				var end = part.endIndex
				while end > part.startIndex {
					end = part.index(before: end)
					if end < part.endIndex, part[end].isLetter, !part[end].isUppercase {
						continue
					}
					if names.contains(Self.lowered(String(part[..<end]))) {
						short = "#" + part[end...]; break
					}
				}
			}
			short = short.filter { !$0.isNumber }
			if short == "#", parts.last == "#" {
				continue
			}
			parts.append(short)
		}
		// Which name it is doesn't matter, only whether it's one of SafeDI's own that stands in every app.
		let result = parts.contains { $0.contains("#") } || parts.contains("H") || parts.first.map { ["up", "values"].contains($0) } ?? false || name.hasSuffix("_Scope") || name.hasSuffix("_Values") ? "#" : parts.joined(separator: "_")
		words[name] = result
		return result
	}

	/// How a type is spelled doesn't change which object goes where, so only its kind counts.
	private static func short(_ type: TypeSyntax) -> String {
		if let optional = type.as(OptionalTypeSyntax.self) {
			return short(optional.wrappedType) + "?"
		}
		if let attributed = type.as(AttributedTypeSyntax.self) {
			let isAutoclosure = attributed.attributes.contains { $0.trimmedDescription == "@autoclosure" }
			return (isAutoclosure ? "@autoclosure " : "") + short(attributed.baseType)
		}
		if let tuple = type.as(TupleTypeSyntax.self) {
			if tuple.elements.count == 1, let only = tuple.elements.first {
				return short(only.type)
			}
			return "(…)"
		}
		if type.is(FunctionTypeSyntax.self) {
			return "->"
		}
		if let named = type.as(IdentifierTypeSyntax.self) {
			if Program.wrappers.contains(named.name.text) || ["Void", "Self"].contains(named.name.text) {
				return named.name.text
			}
			return "T"
		}
		if type.is(MemberTypeSyntax.self) || type.is(SomeOrAnyTypeSyntax.self) {
			return "T"
		}
		return type.kind.syntaxNodeType == ArrayTypeSyntax.self ? "[T]" : "\(type.kind)"
	}

	private mutating func keep(_ form: String, _ node: Syntax) {
		if found[form] == nil {
			found[form] = String(node.trimmedDescription.prefix(200))
		}
	}

	private mutating func form(_ node: Syntax) -> String {
		if let token = node.as(TokenSyntax.self) {
			switch token.tokenKind {
			case let .identifier(name): return word(name)
			case .integerLiteral, .floatLiteral: return "0"
			case .stringSegment: return "s"
			case .endOfFile: return ""
			default: return token.text
			}
		}
		// Mocks aren't part of the app.
		if let conditional = node.as(IfConfigDeclSyntax.self) {
			for clause in conditional.clauses where clause.condition?.trimmedDescription != "DEBUG" {
				if let elements = clause.elements {
					_ = form(Syntax(elements))
				}
			}
			return ""
		}
		if let type = node.as(TypeSyntax.self) {
			return Self.short(type)
		}
		if let block = node.as(CodeBlockSyntax.self) {
			for item in block.statements {
				_ = form(Syntax(item))
			}
			return "{}"
		}
		if let members = node.as(MemberBlockSyntax.self) {
			for item in members.members {
				keep(form(Syntax(item.decl)), Syntax(item.decl))
			}
			return "{}"
		}
		if let item = node.as(CodeBlockItemSyntax.self) {
			let made = form(Syntax(item.item))
			keep(made, node)
			return made
		}
		if let closure = node.as(ClosureExprSyntax.self) {
			let signature = closure.signature.map { form(Syntax($0)) } ?? ""
			for item in closure.statements {
				_ = form(Syntax(item))
			}
			keep("{ \(signature) … }", node)
			return "{…}"
		}
		if let call = node.as(FunctionCallExprSyntax.self) {
			let callee = form(Syntax(call.calledExpression))
			let arguments = Set(call.arguments.map { form(Syntax($0.expression)) }).sorted().joined(separator: ", ")
			let trailing = call.trailingClosure.map { form(Syntax($0)) } ?? ""
			keep("\(callee)(\(arguments))\(trailing)", node)
			return callee + "(…)" + trailing
		}
		// How many parameters, elements or attributes stand in a row says nothing about the form.
		if node.is(FunctionParameterListSyntax.self) || node.is(TupleTypeElementListSyntax.self) || node.is(GenericArgumentListSyntax.self) || node.is(LabeledExprListSyntax.self) || node.is(InheritedTypeListSyntax.self) {
			return Set(node.children(viewMode: .sourceAccurate).map { child in form(child).replacing(" ,", with: "") }).sorted().joined(separator: ", ")
		}
		return node.children(viewMode: .sourceAccurate).map { form($0) }.filter { !$0.isEmpty }.joined(separator: " ")
	}
}

/// The forms of an app's generated code, each with an example.
public func forms(_ sources: [ModuleSource]) -> [String: String] {
	Forms(sources).found
}
