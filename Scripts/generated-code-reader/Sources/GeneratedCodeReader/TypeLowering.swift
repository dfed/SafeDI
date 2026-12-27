import SwiftSyntax

extension TypeExpression {
	init(_ syntax: TypeSyntax) {
		if let type = syntax.as(IdentifierTypeSyntax.self) {
			self = .named([(type.name.plain, Self.arguments(type.genericArgumentClause))])
		} else if let type = syntax.as(MemberTypeSyntax.self) {
			let member = (name: type.name.plain, arguments: Self.arguments(type.genericArgumentClause))
			switch TypeExpression(type.baseType) {
			case let .named(path): self = .named(path + [member])
			case .function, .optional, .tuple, .collection, .unknown: self = .unknown(syntax.trimmedDescription)
			}
		} else if let type = syntax.as(OptionalTypeSyntax.self) {
			self = .optional(.init(type.wrappedType))
		} else if let type = syntax.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
			self = .optional(.init(type.wrappedType))
		} else if let type = syntax.as(AttributedTypeSyntax.self) {
			self = .init(type.baseType)
		} else if let type = syntax.as(SomeOrAnyTypeSyntax.self) {
			self = .init(type.constraint)
		} else if let type = syntax.as(FunctionTypeSyntax.self) {
			self = .function(type.parameters.map { .init($0.type) }, .init(type.returnClause.type))
		} else if let type = syntax.as(TupleTypeSyntax.self) {
			let elements = type.elements.map { (label: $0.firstName?.plain, type: TypeExpression($0.type)) }
			self = elements.count == 1 ? elements[0].type : .tuple(elements)
		} else if let type = syntax.as(ArrayTypeSyntax.self) {
			self = .collection([.init(type.element)])
		} else if let type = syntax.as(DictionaryTypeSyntax.self) {
			self = .collection([.init(type.key), .init(type.value)])
		} else {
			self = .unknown(syntax.trimmedDescription)
		}
	}

	private static func arguments(_ clause: GenericArgumentClauseSyntax?) -> [TypeExpression] {
		clause?.arguments.map { argument in
			if let type = argument.argument.as(TypeSyntax.self) {
				.init(type)
			} else {
				.unknown(argument.trimmedDescription)
			}
		} ?? []
	}

	/// The type an expression names, as in `Instantiator<Home>` before its closure.
	init?(expression: ExprSyntax) {
		if let expression = expression.as(DeclReferenceExprSyntax.self) {
			self = .named([(expression.baseName.plain, [])])
		} else if let expression = expression.as(MemberAccessExprSyntax.self), let base = expression.base, case let .named(path)? = TypeExpression(expression: base) {
			self = .named(path + [(expression.declName.baseName.plain, [])])
		} else if let expression = expression.as(GenericSpecializationExprSyntax.self), case let .named(path)? = TypeExpression(expression: expression.expression), let last = path.last {
			self = .named(path.dropLast() + [(last.name, Self.arguments(expression.genericArgumentClause))])
		} else if let expression = expression.as(TypeExprSyntax.self) {
			self.init(expression.type)
		} else if let expression = expression.as(TupleExprSyntax.self), expression.elements.count == 1, let only = expression.elements.first {
			self.init(expression: only.expression)
		} else {
			return nil
		}
	}

	var text: String {
		switch self {
		case let .named(path): path.map { $0.name + ($0.arguments.isEmpty ? "" : "<" + $0.arguments.map(\.text).joined(separator: ", ") + ">") }.joined(separator: ".")
		case let .function(parameters, result): "(" + parameters.map(\.text).joined(separator: ", ") + ") -> " + result.text
		case let .optional(wrapped): wrapped.text + "?"
		case let .tuple(elements): "(" + elements.map { ($0.label.map { $0 + ": " } ?? "") + $0.type.text }.joined(separator: ", ") + ")"
		case let .collection(elements): "[" + elements.map(\.text).joined(separator: ": ") + "]"
		case let .unknown(text): text
		}
	}
}

extension TokenSyntax {
	/// The name without backticks.
	var plain: String {
		let text = text
		return text.first == "`" ? String(text.dropFirst().dropLast()) : text
	}
}
