import SwiftOperators
import SwiftSyntax

/// Turns the syntax of function bodies into `Code`, with every local name resolved to a frame and a slot.
final class Lowering {
	private var identifiers = 0
	let conditions: Set<String>
	let moduleNames: Set<String>
	private var functions: [FunctionScope] = []
	/// Declares the types that stand inside a function, and gives the place in which its code sees them.
	var declareLocal: (([DeclSyntax], TypeContext) -> TypeContext)?

	init(conditions: Set<String>, moduleNames: Set<String>) {
		self.conditions = conditions
		self.moduleNames = moduleNames
	}

	private final class Block {
		/// Names in the order they were declared, so that code outside a function sees only what stands above it.
		var variables: [(name: String, slot: Int)] = []
		var functions: [(name: String, code: Code, syntax: FunctionDeclSyntax)] = []
		/// Every `let` and `var` of the block, for the functions declared in it, which may name a later one.
		var later: [String: Int] = [:]
		/// Those that stand before the function being read.
		var earlier: Set<String> = []
	}

	private final class FunctionScope {
		let code: Code
		/// A local function sees names of the block around it that are declared further down. A closure doesn't.
		let seesLater: Bool
		var blocks: [Block] = [Block()]
		init(code: Code, seesLater: Bool) {
			self.code = code
			self.seesLater = seesLater
		}

		func slot(_ name: String) -> Int {
			let slot = code.slotCount
			code.slotCount += 1
			blocks[blocks.count - 1].variables.append((name, slot))
			return slot
		}
	}

	private var scope: FunctionScope {
		functions[functions.count - 1]
	}

	/// Whether what is lowered now is SafeDI's own code. A function or closure inside it is SafeDI's too.
	var isGenerated = false

	func code(_ name: String, _ context: TypeContext) -> Code {
		identifiers += 1
		let code = Code(identifier: identifiers, name: name, context: context)
		code.isGenerated = isGenerated
		return code
	}

	// MARK: Declarations

	func parameters(_ clause: FunctionParameterClauseSyntax, scope: (String) -> Int) -> [Parameter] {
		clause.parameters.map { parameter in
			let first = parameter.firstName.plain
			let name = parameter.secondName?.plain ?? first
			let isAutoclosure = parameter.type.as(AttributedTypeSyntax.self)?.attributes.contains { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "autoclosure" } ?? false
			return Parameter(
				label: first == "_" ? nil : first,
				slot: scope(name),
				name: name,
				type: .init(parameter.type),
				initial: parameter.defaultValue.map { expression($0.value) },
				isAutoclosure: isAutoclosure,
				isVariadic: parameter.ellipsis != nil,
			)
		}
	}

	func function(_ syntax: FunctionDeclSyntax, _ context: TypeContext) -> Code {
		let types = (syntax.body?.statements ?? []).compactMap {
			item -> DeclSyntax? in if case let .decl(declaration) = item.item {
				declaration
			} else {
				nil
			}
		}
		let context = declareLocal?(types, context) ?? context
		let code = code(syntax.name.plain, context)
		lower(code, parameters: syntax.signature.parameterClause, returnType: syntax.signature.returnClause?.type, generics: syntax.genericParameterClause, body: syntax.body, seesLater: true)
		code.isStatic = syntax.modifiers.contains { ["static", "class"].contains($0.name.text) }
		code.isPublic = syntax.modifiers.contains { ["public", "open", "package"].contains($0.name.text) }
		return code
	}

	func initializer(_ syntax: InitializerDeclSyntax, _ context: TypeContext) -> Code {
		let code = code("init", context)
		lower(code, parameters: syntax.signature.parameterClause, returnType: nil, generics: syntax.genericParameterClause, body: syntax.body, seesLater: true)
		code.isFailable = syntax.optionalMark != nil
		code.isPublic = syntax.modifiers.contains { ["public", "open", "package"].contains($0.name.text) }
		return code
	}

	private func lower(_ code: Code, parameters clause: FunctionParameterClauseSyntax, returnType: TypeSyntax?, generics: GenericParameterClauseSyntax?, body: CodeBlockSyntax?, seesLater: Bool) {
		code.genericNames = generics?.parameters.map(\.name.plain) ?? []
		functions.append(FunctionScope(code: code, seesLater: seesLater))
		defer { functions.removeLast() }
		code.returnType = returnType.map(TypeExpression.init)
		code.parameters = parameters(clause) { scope.slot($0) }
		scope.blocks.append(Block())
		code.body = body.map { statements($0.statements, returnsLast: returnType != nil) } ?? [.notRead("function without a body: \(code.name)")]
	}

	/// A computed property's getter, or an initial value: no parameters.
	func getter(_ name: String, _ body: CodeBlockItemListSyntax, _ type: TypeExpression?, _ context: TypeContext) -> Code {
		let code = code(name, context)
		functions.append(FunctionScope(code: code, seesLater: true))
		defer { functions.removeLast() }
		code.returnType = type
		code.body = statements(body, returnsLast: true)
		return code
	}

	func initialValue(_ name: String, _ value: ExprSyntax, _ type: TypeExpression?, _ context: TypeContext) -> Code {
		let code = code(name, context)
		functions.append(FunctionScope(code: code, seesLater: true))
		defer { functions.removeLast() }
		code.returnType = type
		code.body = [.returning(expression(value))]
		return code
	}

	// MARK: Statements

	private func expanded(_ items: CodeBlockItemListSyntax) -> [CodeBlockItemSyntax] {
		items.flatMap { item -> [CodeBlockItemSyntax] in
			guard case let .decl(declaration) = item.item, let conditional = declaration.as(IfConfigDeclSyntax.self) else { return [item] }
			guard let clause = active(conditional), case let .statements(inner)? = clause.elements else { return [] }
			return expanded(inner)
		}
	}

	func active(_ conditional: IfConfigDeclSyntax) -> IfConfigClauseSyntax? {
		conditional.clauses.first { clause in clause.condition.map { holds($0) } ?? true }
	}

	/// The condition that stands for a module in Swift 5's language mode. Without it, `#if swift(>=6)` holds.
	static let swiftFive = "swift 5"

	/// Whether `>=5.9` or the like holds for Swift 5 too.
	private func isBelowSix(_ version: String) -> Bool {
		version.drop { !$0.isNumber }.first.map { $0 < "6" } ?? false
	}

	private func holds(_ condition: ExprSyntax) -> Bool {
		if let name = condition.as(DeclReferenceExprSyntax.self) {
			return conditions.contains(name.baseName.text)
		}
		if let literal = condition.as(BooleanLiteralExprSyntax.self) {
			return literal.literal.text == "true"
		}
		if let not = condition.as(PrefixOperatorExprSyntax.self) {
			return !holds(not.expression)
		}
		if let tuple = condition.as(TupleExprSyntax.self), let only = tuple.elements.first {
			return holds(only.expression)
		}
		if let call = condition.as(FunctionCallExprSyntax.self) {
			let argument = call.arguments.first?.expression.trimmedDescription ?? ""
			switch call.calledExpression.trimmedDescription {
			case "canImport": return moduleNames.contains(argument) || ["SafeDI", "Foundation", "Dispatch", "Synchronization"].contains(argument)
			case "os": return argument == "macOS"
			case "swift": return !conditions.contains(Self.swiftFive) || isBelowSix(argument)
			case "compiler": return true
			default: return false
			}
		}
		if let folded = OperatorTable.standardOperators.foldAll(condition, errorHandler: { _ in }).as(ExprSyntax.self)?.as(InfixOperatorExprSyntax.self) {
			switch folded.operator.trimmedDescription {
			case "&&": return holds(folded.leftOperand) && holds(folded.rightOperand)
			case "||": return holds(folded.leftOperand) || holds(folded.rightOperand)
			default: return false
			}
		}
		return false
	}

	private func block(_ items: CodeBlockItemListSyntax, returnsLast: Bool = false) -> [Statement] {
		scope.blocks.append(Block())
		defer { scope.blocks.removeLast() }
		return statements(items, returnsLast: returnsLast)
	}

	private func statements(_ list: CodeBlockItemListSyntax, returnsLast: Bool) -> [Statement] {
		let items = expanded(list)
		let block = scope.blocks[scope.blocks.count - 1]
		// Functions come first, since they can call each other; their bodies are read last, when the block's names are known.
		var earlier: Set<String> = []
		var seen: [Set<String>] = []
		for item in items {
			guard case let .decl(declaration) = item.item else { continue }
			if let function = declaration.as(FunctionDeclSyntax.self) {
				block.functions.append((function.name.plain, code(function.name.plain, scope.code.context), function))
				seen.append(earlier)
			} else if let variable = declaration.as(VariableDeclSyntax.self) {
				for binding in variable.bindings {
					if let pattern = binding.pattern.as(IdentifierPatternSyntax.self) {
						block.later[pattern.identifier.plain] = scope.code.slotCount
						earlier.insert(pattern.identifier.plain)
						scope.code.slotCount += 1
					}
				}
			}
		}
		for ((_, code, syntax), before) in zip(block.functions, seen) {
			block.earlier = before
			lower(code, parameters: syntax.signature.parameterClause, returnType: syntax.signature.returnClause?.type, generics: syntax.genericParameterClause, body: syntax.body, seesLater: true)
		}
		var result: [Statement] = []
		for (index, item) in items.enumerated() {
			let isOnly = returnsLast && items.count == 1 && index == 0
			switch item.item {
			case let .decl(declaration):
				result += local(declaration, block)
			case let .stmt(statement):
				result.append(self.statement(statement, isValue: isOnly))
			case let .expr(expression):
				if isOnly {
					result.append(.returning(self.expression(expression)))
				} else {
					result.append(.expression(self.expression(expression)))
				}
			}
		}
		return result
	}

	private func local(_ declaration: DeclSyntax, _ block: Block) -> [Statement] {
		if declaration.is(FunctionDeclSyntax.self) {
			return []
		}
		if declaration.is(StructDeclSyntax.self) || declaration.is(ClassDeclSyntax.self) || declaration.is(TypeAliasDeclSyntax.self), functions.count == 1 {
			return []
		}
		guard let variable = declaration.as(VariableDeclSyntax.self) else { return [.notRead("declaration in a function: \(declaration.kind)")] }
		return variable.bindings.map { binding in
			guard binding.accessorBlock == nil else { return .notRead("computed local variable") }
			let type = binding.typeAnnotation.map { TypeExpression($0.type) }
			let value = binding.initializer.map { expression($0.value) }
			if let pattern = binding.pattern.as(IdentifierPatternSyntax.self) {
				let name = pattern.identifier.plain
				guard let slot = block.later[name] else { return .notRead("local variable \(name)") }
				block.variables.append((name, slot))
				return value.map { .bind(slot: slot, type: type, value: $0) } ?? .declare(slot: slot)
			}
			if binding.pattern.is(WildcardPatternSyntax.self), let value {
				return .expression(value)
			}
			if let tuple = binding.pattern.as(TuplePatternSyntax.self), let value {
				return .bindTuple(tuple.elements.map { element in element.pattern.as(IdentifierPatternSyntax.self).map { scope.slot($0.identifier.plain) } }, value: value)
			}
			return .notRead("pattern \(binding.pattern.kind)")
		}
	}

	private func statement(_ statement: StmtSyntax, isValue: Bool) -> Statement {
		if let returning = statement.as(ReturnStmtSyntax.self) {
			return .returning(returning.expression.map { expression($0) })
		}
		if let wrapped = statement.as(ExpressionStmtSyntax.self) {
			if let branch = wrapped.expression.as(IfExprSyntax.self) {
				return self.branch(branch, isValue: isValue)
			}
			if let choice = wrapped.expression.as(SwitchExprSyntax.self) {
				return self.choice(choice, isValue: isValue)
			}
			return isValue ? .returning(expression(wrapped.expression)) : .expression(expression(wrapped.expression))
		}
		if let guarding = statement.as(GuardStmtSyntax.self) {
			// The names a guard binds belong to the block around it.
			let otherwise = block(guarding.body.statements)
			return .guarding(conditionList(guarding.conditions), otherwise)
		}
		if let looping = statement.as(WhileStmtSyntax.self) {
			scope.blocks.append(Block())
			defer { scope.blocks.removeLast() }
			let conditions = conditionList(looping.conditions)
			return .looping(conditions, block(looping.body.statements))
		}
		if let inner = statement.as(DoStmtSyntax.self), inner.catchClauses.isEmpty {
			return .block(block(inner.body.statements))
		}
		return .notRead("statement \(statement.kind)")
	}

	private func conditionList(_ conditions: ConditionElementListSyntax) -> [Condition] {
		conditions.map { element in
			switch element.condition {
			case let .expression(value): return .expression(expression(value))
			case let .optionalBinding(binding):
				let value: Expression = if let initializer = binding.initializer {
					expression(initializer.value)
				} else if let name = binding.pattern.as(IdentifierPatternSyntax.self) {
					self.name(name.identifier.plain, [])
				} else {
					.notRead("binding without a value")
				}
				if let name = binding.pattern.as(IdentifierPatternSyntax.self) {
					return .binding(slot: scope.slot(name.identifier.plain), value: value)
				}
				return .binding(slot: nil, value: value)
			case .availability: return .expression(.literal(.boolean(true)))
			case .matchingPattern: return .expression(.notRead("if case"))
			}
		}
	}

	private func branch(_ syntax: IfExprSyntax, isValue: Bool) -> Statement {
		scope.blocks.append(Block())
		let conditions = conditionList(syntax.conditions)
		let then = block(syntax.body.statements, returnsLast: isValue)
		scope.blocks.removeLast()
		let otherwise: [Statement]? = switch syntax.elseBody {
		case let .codeBlock(body)?: block(body.statements, returnsLast: isValue)
		case let .ifExpr(next)?: [branch(next, isValue: isValue)]
		case nil: nil
		}
		return .branch(conditions, then, otherwise)
	}

	private func choice(_ syntax: SwitchExprSyntax, isValue: Bool) -> Statement {
		let subject = expression(syntax.subject)
		var cases: [(patterns: [CasePattern], body: [Statement])] = []
		for element in syntax.cases {
			guard case let .switchCase(one) = element else { return .notRead("#if in a switch") }
			scope.blocks.append(Block())
			defer { scope.blocks.removeLast() }
			switch one.label {
			case .default: cases.append(([.otherwise], block(one.statements, returnsLast: isValue)))
			case let .case(label):
				var patterns: [CasePattern] = []
				for item in label.caseItems {
					guard item.whereClause == nil, let pattern = pattern(item.pattern) else { return .notRead("case \(item.trimmedDescription)") }
					patterns.append(pattern)
				}
				cases.append((patterns, block(one.statements, returnsLast: isValue)))
			}
		}
		return .choice(subject, cases)
	}

	private func pattern(_ syntax: PatternSyntax) -> CasePattern? {
		if let binding = syntax.as(ValueBindingPatternSyntax.self) {
			return pattern(binding.pattern)
		}
		guard let expression = syntax.as(ExpressionPatternSyntax.self)?.expression else { return nil }
		if let member = expression.as(MemberAccessExprSyntax.self), member.base == nil {
			return .enumeration(member.declName.baseName.plain, [])
		}
		if let call = expression.as(FunctionCallExprSyntax.self), let member = call.calledExpression.as(MemberAccessExprSyntax.self), member.base == nil {
			var slots: [Int?] = []
			for argument in call.arguments {
				var inner = argument.expression.as(PatternExprSyntax.self)?.pattern
				if let binding = inner?.as(ValueBindingPatternSyntax.self) {
					inner = binding.pattern
				}
				if let name = inner?.as(IdentifierPatternSyntax.self) {
					slots.append(scope.slot(name.identifier.plain))
				} else if argument.expression.is(DiscardAssignmentExprSyntax.self) {
					slots.append(nil)
				} else {
					return nil
				}
			}
			return .enumeration(member.declName.baseName.plain, slots)
		}
		return .value(self.expression(expression))
	}

	// MARK: Expressions

	private func name(_ name: String, _ arguments: [TypeExpression]) -> Expression {
		// A variable that stands before the function hides one that the block declares later, so the later ones come second.
		local(name, amongLater: false) ?? local(name, amongLater: true) ?? {
			// It may turn out to be a member of the type around the code.
			scope.code.mentionsSelf = true
			return .name(name, arguments)
		}()
	}

	private func local(_ name: String, amongLater: Bool) -> Expression? {
		var seesLater = false
		for (depth, function) in functions.reversed().enumerated() {
			for block in function.blocks.reversed() {
				if let found = block.variables.last(where: { $0.name == name })?.slot ?? (seesLater && (amongLater || block.earlier.contains(name)) ? block.later[name] : nil) {
					scope.code.references.insert(.init(depth: depth, slot: found))
					return .local(depth: depth, slot: found, name: name)
				}
				let overloads = block.functions.filter { $0.name == name }.map { (depth: depth, code: $0.code) }
				if !overloads.isEmpty {
					scope.code.functionReferences += overloads
					return .localFunctions(overloads, name: name)
				}
			}
			seesLater = seesLater || function.seesLater
		}
		return nil
	}

	private func isLocal(_ name: String) -> Bool {
		functions.contains { $0.blocks.contains { $0.variables.contains { $0.name == name } || $0.later[name] != nil || $0.functions.contains { $0.name == name } } }
	}

	private func arguments(_ list: LabeledExprListSyntax) -> [Argument] {
		list.map { Argument(label: $0.label?.plain, value: expression($0.expression), isTrailingClosure: false) }
	}

	func expression(_ syntax: ExprSyntax) -> Expression {
		if let syntax = syntax.as(SequenceExprSyntax.self) {
			return expression(OperatorTable.standardOperators.foldAll(syntax, errorHandler: { _ in }).as(ExprSyntax.self) ?? ExprSyntax(syntax))
		}
		let lowered = link(syntax)
		return Self.containsOptionalChaining(syntax) ? .chain(lowered) : lowered
	}

	/// Whether the calls and members from here inwards hold a `?`.
	private static func containsOptionalChaining(_ syntax: ExprSyntax) -> Bool {
		var current: ExprSyntax? = syntax
		while let expression = current {
			if expression.is(OptionalChainingExprSyntax.self) {
				return true
			}
			current = expression.as(MemberAccessExprSyntax.self)?.base
				?? expression.as(FunctionCallExprSyntax.self)?.calledExpression
				?? expression.as(SubscriptCallExprSyntax.self)?.calledExpression
				?? expression.as(ForceUnwrapExprSyntax.self)?.expression
		}
		return false
	}

	/// One link of a chain of calls and members, or any other expression.
	private func link(_ syntax: ExprSyntax) -> Expression {
		if let syntax = syntax.as(DeclReferenceExprSyntax.self) {
			switch syntax.baseName.tokenKind {
			case .keyword(.self): scope.code.mentionsSelf = true; return .currentSelf
			case .keyword(.Self): return .name("Self", [])
			case .keyword(.super): scope.code.mentionsSelf = true; return .name("super", [])
			default: return name(syntax.baseName.plain, [])
			}
		}
		if syntax.is(SuperExprSyntax.self) {
			scope.code.mentionsSelf = true; return .name("super", [])
		}
		if let syntax = syntax.as(GenericSpecializationExprSyntax.self) {
			return TypeExpression(expression: ExprSyntax(syntax)).map(Expression.type) ?? .notRead("generic expression")
		}
		if let syntax = syntax.as(TypeExprSyntax.self) {
			return .type(.init(syntax.type))
		}
		if let syntax = syntax.as(MemberAccessExprSyntax.self) {
			let member = syntax.declName.baseName.plain
			guard let base = syntax.base else { return .implicitMember(member) }
			if member == "self" {
				// `X.self` says a type; `value.self` is the value.
				if let type = TypeExpression(expression: base), case let .named(path) = type, let first = path.first, first.name.first?.isUppercase ?? false || !isLocal(first.name) {
					return .metatype(.type(type))
				}
				if base.is(TypeExprSyntax.self) || base.is(TupleExprSyntax.self) || base.is(ArrayExprSyntax.self) {
					return .literal(.void)
				}
				return link(base)
			}
			return .member(link(base), member)
		}
		if let syntax = syntax.as(FunctionCallExprSyntax.self) {
			var all = arguments(syntax.arguments)
			if let trailing = syntax.trailingClosure {
				all.append(.init(label: nil, value: closure(trailing), isTrailingClosure: true))
			}
			for trailing in syntax.additionalTrailingClosures {
				all.append(.init(label: trailing.label.plain, value: closure(trailing.closure), isTrailingClosure: true))
			}
			return .call(link(syntax.calledExpression), all)
		}
		if let syntax = syntax.as(SubscriptCallExprSyntax.self), syntax.arguments.count == 1, let key = syntax.arguments.first, key.label == nil {
			return .subscripted(link(syntax.calledExpression), expression(key.expression))
		}
		if let syntax = syntax.as(SubscriptCallExprSyntax.self), syntax.arguments.map(\.label?.text) == [nil, "default"], syntax.arguments.last?.expression.is(IntegerLiteralExprSyntax.self) == true {
			return .count(in: link(syntax.calledExpression))
		}
		if let syntax = syntax.as(ClosureExprSyntax.self) {
			return closure(syntax)
		}
		if let syntax = syntax.as(OptionalChainingExprSyntax.self) {
			return .optionalChaining(link(syntax.expression))
		}
		if let syntax = syntax.as(ForceUnwrapExprSyntax.self) {
			return .forceUnwrap(link(syntax.expression))
		}
		if syntax.is(NilLiteralExprSyntax.self) {
			return .literal(.none)
		}
		if let syntax = syntax.as(BooleanLiteralExprSyntax.self) {
			return .literal(.boolean(syntax.literal.text == "true"))
		}
		if let syntax = syntax.as(IntegerLiteralExprSyntax.self) {
			return Int(syntax.literal.text.filter { $0 != "_" }).map { .literal(.integer($0)) } ?? .notRead("number \(syntax.literal.text)")
		}
		if let syntax = syntax.as(FloatLiteralExprSyntax.self) {
			return Double(syntax.literal.text.filter { $0 != "_" }).map { .literal(.number($0)) } ?? .notRead("number \(syntax.literal.text)")
		}
		if let syntax = syntax.as(StringLiteralExprSyntax.self) {
			let parts: [Expression] = syntax.segments.flatMap { segment -> [Expression] in
				switch segment {
				case let .stringSegment(text): [.literal(.string(text.content.text))]
				case let .expressionSegment(inner): inner.expressions.map { expression($0.expression) }
				}
			}
			if parts.isEmpty {
				return .literal(.string(""))
			}
			if parts.count == 1, case .literal(.string) = parts[0] {
				return parts[0]
			}
			return .interpolation(parts)
		}
		if let syntax = syntax.as(TupleExprSyntax.self) {
			if syntax.elements.count == 1, let only = syntax.elements.first, only.label == nil {
				return expression(only.expression)
			}
			if syntax.elements.isEmpty {
				return .literal(.void)
			}
			return .tuple(syntax.elements.map { ($0.label?.plain, expression($0.expression)) })
		}
		if let syntax = syntax.as(ArrayExprSyntax.self) {
			return .array(syntax.elements.map { expression($0.expression) })
		}
		if let syntax = syntax.as(DictionaryExprSyntax.self) {
			switch syntax.content {
			case .colon: return .dictionary([])
			case let .elements(elements): return .dictionary(elements.map { (expression($0.key), expression($0.value)) })
			}
		}
		if let syntax = syntax.as(TernaryExprSyntax.self) {
			return .ternary(expression(syntax.condition), expression(syntax.thenExpression), expression(syntax.elseExpression))
		}
		if let syntax = syntax.as(InfixOperatorExprSyntax.self) {
			let left = syntax.leftOperand, right = syntax.rightOperand
			if syntax.operator.is(AssignmentExprSyntax.self) {
				return .assign(left.is(DiscardAssignmentExprSyntax.self) ? .discard : expression(left), expression(right))
			}
			let name = syntax.operator.trimmedDescription
			if ["+=", "-=", "*=", "|=", "&=", "^="].contains(name) {
				return .assign(expression(left), .binary(String(name.dropLast()), expression(left), expression(right)))
			}
			return .binary(name, expression(left), expression(right))
		}
		if let syntax = syntax.as(PrefixOperatorExprSyntax.self), syntax.operator.text == "!" {
			return .not(expression(syntax.expression))
		}
		if let syntax = syntax.as(PrefixOperatorExprSyntax.self), syntax.operator.text == "-", case let .literal(.integer(number)) = expression(syntax.expression) {
			return .literal(.integer(-number))
		}
		if let syntax = syntax.as(AsExprSyntax.self) {
			return .cast(expression(syntax.expression), .init(syntax.type), isConditional: syntax.questionOrExclamationMark?.text == "?")
		}
		if let syntax = syntax.as(TryExprSyntax.self) {
			return syntax.questionOrExclamationMark == nil ? expression(syntax.expression) : .attempt(expression(syntax.expression))
		}
		if let syntax = syntax.as(AwaitExprSyntax.self) {
			return expression(syntax.expression)
		}
		if let syntax = syntax.as(UnsafeExprSyntax.self) {
			return expression(syntax.expression)
		}
		if let syntax = syntax.as(ConsumeExprSyntax.self) {
			return expression(syntax.expression)
		}
		if let syntax = syntax.as(IfExprSyntax.self) {
			return .conditional(branch(syntax, isValue: true))
		}
		if let syntax = syntax.as(SwitchExprSyntax.self) {
			return .conditional(choice(syntax, isValue: true))
		}
		if syntax.is(DiscardAssignmentExprSyntax.self) {
			return .discard
		}
		if let syntax = syntax.as(MacroExpansionExprSyntax.self) {
			return .notRead("macro #\(syntax.macroName.text)")
		}
		return .notRead("expression \(syntax.kind)")
	}

	private func closure(_ syntax: ClosureExprSyntax) -> Expression {
		let code = code("closure", scope.code.context)
		scope.code.closures.append(code)
		// The values of a capture list are worked out in the code around the closure.
		var captured: [(name: String, value: Expression)] = []
		for capture in syntax.signature?.capture?.items ?? [] {
			let name = capture.name.plain
			if name == "self" {
				continue
			}
			captured.append((name, capture.initializer.map { expression($0.value) } ?? self.name(name, [])))
		}
		functions.append(FunctionScope(code: code, seesLater: false))
		defer { functions.removeLast() }
		func add(_ name: String, _ type: TypeSyntax?) {
			code.parameters.append(.init(label: nil, slot: scope.slot(name), name: name, type: type.map(TypeExpression.init), initial: nil, isAutoclosure: false, isVariadic: false))
		}
		switch syntax.signature?.parameterClause {
		case let .simpleInput(names)?: for name in names {
				add(name.name.plain, nil)
			}
		case let .parameterClause(clause)?: for parameter in clause.parameters {
				add((parameter.secondName ?? parameter.firstName).plain, parameter.type)
			}
		case nil:
			let highest = DollarFinder.highest(in: syntax.statements)
			if highest >= 0 {
				for index in 0...highest {
					add("$\(index)", nil)
				}
			}
		}
		for (name, value) in captured {
			code.captures.append((scope.slot(name), value))
		}
		code.returnType = syntax.signature?.returnClause.map { TypeExpression($0.type) }
		scope.blocks.append(Block())
		code.body = statements(syntax.statements, returnsLast: true)
		return .closure(code)
	}

	private final class DollarFinder: SyntaxVisitor {
		var highest = -1
		static func highest(in statements: CodeBlockItemListSyntax) -> Int {
			let finder = DollarFinder(viewMode: .sourceAccurate)
			finder.walk(statements)
			return finder.highest
		}

		override func visit(_: ClosureExprSyntax) -> SyntaxVisitorContinueKind {
			.skipChildren
		}

		override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
			if case let .dollarIdentifier(text) = node.baseName.tokenKind, let index = Int(text.dropFirst()) {
				highest = max(highest, index)
			}
			return .visitChildren
		}
	}
}
