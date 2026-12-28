import SwiftOperators
import SwiftParser
import SwiftSyntax

/// The source of one module of an app: what a person wrote, and what SafeDI generated for it.
public struct ModuleSource {
	public let name: String
	public let written: String
	public let generated: String
	public init(name: String, written: String, generated: String) {
		self.name = name
		self.written = written
		self.generated = generated
	}
}

/// Every declaration of an app, ready to be followed.
final class Program {
	let modules: [Module]
	private(set) var instantiables: [Instantiable] = []
	private let lowering: Lowering

	init(_ sources: [ModuleSource], conditions: Set<String>) {
		lowering = Lowering(conditions: conditions, moduleNames: Set(sources.map(\.name)))
		modules = sources.map { Module(name: $0.name) }
		lowering.declareLocal = { [unowned self] declarations, context in
			let types = declarations.filter { TypeDeclaration($0) != nil || $0.is(TypeAliasDeclSyntax.self) }
			if types.isEmpty {
				return context
			}
			let place = Nominal(name: "function", module: context.module, outer: context.nominal, kind: .structure, genericNames: [])
			place.isFunction = true
			declareTypes(types, module: context.module, outer: place)
			for type in types.compactMap(TypeDeclaration.init) {
				if let nominal = place.nested[type.name] {
					fill(nominal, type, isGenerated: true)
				}
			}
			return self.context(context.module, place)
		}
		var parsed: [(Module, SourceFileSyntax, Bool)] = []
		for (source, module) in zip(sources, modules) {
			parsed.append((module, Parser.parse(source: source.written), false))
			parsed.append((module, Parser.parse(source: source.generated), true))
		}
		// Types first, then what extensions add to them, since an extension can stand in another module.
		for (module, file, _) in parsed {
			declareTypes(items(file.statements), module: module, outer: nil)
		}
		for (module, file, _) in parsed {
			declareTypesInExtensions(items(file.statements), module: module)
		}
		for (module, file, isGenerated) in parsed {
			lowering.isGenerated = isGenerated
			fill(items(file.statements), module: module, isGenerated: isGenerated)
		}
	}

	private func items(_ list: CodeBlockItemListSyntax) -> [DeclSyntax] {
		list.flatMap { item -> [DeclSyntax] in
			guard case let .decl(declaration) = item.item else { return [] }
			guard let conditional = declaration.as(IfConfigDeclSyntax.self) else { return [declaration] }
			guard case let .statements(inner)? = lowering.active(conditional)?.elements else { return [] }
			return items(inner)
		}
	}

	private func members(_ block: MemberBlockSyntax) -> [DeclSyntax] {
		func flat(_ list: MemberBlockItemListSyntax) -> [DeclSyntax] {
			list.flatMap { item -> [DeclSyntax] in
				guard let conditional = item.decl.as(IfConfigDeclSyntax.self) else { return [item.decl] }
				guard case let .decls(inner)? = lowering.active(conditional)?.elements else { return [] }
				return flat(inner)
			}
		}
		return flat(block.members)
	}

	private struct TypeDeclaration {
		let name: String, kind: Nominal.Kind, generics: [String], members: MemberBlockSyntax, attributes: AttributeListSyntax, inherited: InheritanceClauseSyntax?
		init?(_ declaration: DeclSyntax) {
			func names(_ clause: GenericParameterClauseSyntax?) -> [String] {
				clause?.parameters.map(\.name.plain) ?? []
			}
			if let type = declaration.as(StructDeclSyntax.self) {
				(name, kind, generics, members, attributes, inherited) = (type.name.plain, .structure, names(type.genericParameterClause), type.memberBlock, type.attributes, type.inheritanceClause)
			} else if let type = declaration.as(ClassDeclSyntax.self) {
				(name, kind, generics, members, attributes, inherited) = (type.name.plain, .reference, names(type.genericParameterClause), type.memberBlock, type.attributes, type.inheritanceClause)
			} else if let type = declaration.as(ActorDeclSyntax.self) {
				(name, kind, generics, members, attributes, inherited) = (type.name.plain, .reference, names(type.genericParameterClause), type.memberBlock, type.attributes, type.inheritanceClause)
			} else if let type = declaration.as(EnumDeclSyntax.self) {
				(name, kind, generics, members, attributes, inherited) = (type.name.plain, .enumeration, names(type.genericParameterClause), type.memberBlock, type.attributes, type.inheritanceClause)
			} else if let type = declaration.as(ProtocolDeclSyntax.self) {
				(name, kind, generics, members, attributes, inherited) = (type.name.plain, .proto, [], type.memberBlock, type.attributes, type.inheritanceClause)
			} else {
				return nil
			}
		}
	}

	private func declareTypes(_ declarations: [DeclSyntax], module: Module, outer: Nominal?) {
		for declaration in declarations {
			if let type = TypeDeclaration(declaration) {
				let nominal = Nominal(name: type.name, module: module, outer: outer, kind: type.kind, genericNames: type.generics)
				nominal.isSeenOutside = declaration.asProtocol(WithModifiersSyntax.self)?.modifiers.contains { ["public", "open", "package"].contains($0.name.text) } ?? false
				if let outer {
					outer.nest(nominal)
				} else {
					module.types[type.name] = nominal
				}
				declareTypes(members(type.members), module: module, outer: nominal)
			} else if let alias = declaration.as(TypeAliasDeclSyntax.self) {
				let use = TypeUse(expression: .init(alias.initializer.value), context: context(module, outer))
				if let outer {
					outer.aliases[alias.name.plain] = use
				} else {
					module.aliases[alias.name.plain] = use
				}
			} else if let imported = declaration.as(ImportDeclSyntax.self), outer == nil {
				let path = imported.path.map(\.name.plain)
				if imported.importKindSpecifier != nil, path.count == 2 {
					module.importedTypes[path[1]] = path[0]
				}
				if let first = path.first, !module.imports.contains(first) {
					module.imports.append(first)
				}
			}
		}
	}

	private func declareTypesInExtensions(_ declarations: [DeclSyntax], module: Module) {
		for declaration in declarations {
			guard let syntax = declaration.as(ExtensionDeclSyntax.self), let nominal = extended(syntax, module) else { continue }
			declareTypes(members(syntax.memberBlock), module: module, outer: nominal)
		}
	}

	private func extended(_ syntax: ExtensionDeclSyntax, _ module: Module) -> Nominal? {
		guard case let .nominal(nominal, _, _)? = try? resolve(.init(syntax.extendedType), context(module, nil)) else {
			// A type of the platform: made up here, so that what the extension adds is found.
			if case let .named(path) = TypeExpression(syntax.extendedType), let last = path.last, path.count == 1 {
				let made = Nominal(name: last.name, module: module, outer: nil, kind: .structure, genericNames: [])
				module.types[last.name] = made
				return made
			}
			return nil
		}
		return nominal
	}

	private func context(_ module: Module, _ nominal: Nominal?) -> TypeContext {
		TypeContext(module: module, nominal: nominal, parent: nil)
	}

	private func fill(_ declarations: [DeclSyntax], module: Module, isGenerated: Bool) {
		for declaration in declarations {
			if let type = TypeDeclaration(declaration) {
				if let nominal = module.types[type.name] {
					fill(nominal, type, isGenerated: isGenerated)
				}
			} else if let syntax = declaration.as(ExtensionDeclSyntax.self) {
				guard let nominal = extended(syntax, module) else { continue }
				if !isGenerated {
					note(syntax.attributes, on: nominal, members: members(syntax.memberBlock), isExtension: true, module: module)
				}
				add(members(syntax.memberBlock), to: nominal, module: module, isExtension: true, isGenerated: isGenerated)
				nominal.inherited += uses(syntax.inheritanceClause, context(module, nominal))
			} else if let function = declaration.as(FunctionDeclSyntax.self) {
				let code = lowering.function(function, context(module, nil))
				code.isGenerated = isGenerated
				code.isWritten = !isGenerated
				module.functions[code.name, default: []].append(code)
			} else if let variable = declaration.as(VariableDeclSyntax.self) {
				for property in stored(variable, context(module, nil)) {
					module.variables[property.name] = property
				}
			}
		}
	}

	private func uses(_ clause: InheritanceClauseSyntax?, _ context: TypeContext) -> [TypeUse] {
		clause?.inheritedTypes.map { TypeUse(expression: .init($0.type), context: context) } ?? []
	}

	private func fill(_ nominal: Nominal, _ type: TypeDeclaration, isGenerated: Bool) {
		let inside = context(nominal.module, nominal)
		nominal.inherited += uses(type.inherited, inside)
		let all = members(type.members)
		if !isGenerated {
			note(type.attributes, on: nominal, members: all, isExtension: false, module: nominal.module)
		}
		add(all, to: nominal, module: nominal.module, isExtension: false, isGenerated: isGenerated)
	}

	private func stored(_ variable: VariableDeclSyntax, _ context: TypeContext) -> [StoredProperty] {
		variable.bindings.compactMap { binding in
			guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.plain else { return nil }
			var hasObservers = false
			switch binding.accessorBlock?.accessors {
			case .getter?: return nil
			case let .accessors(list)?:
				if list.contains(where: { ["get", "_read", "unsafeAddress"].contains($0.accessorSpecifier.text) }) {
					return nil
				}
				hasObservers = true
			case nil: break
			}
			let type = binding.typeAnnotation.map { TypeExpression($0.type) }
			let code = binding.initializer.map { lowering.initialValue(name, $0.value, type, context) }
			return StoredProperty(
				name: name, type: type, initial: nil, initialCode: code,
				isLazy: variable.modifiers.contains { $0.name.text == "lazy" },
				isLet: variable.bindingSpecifier.text == "let",
				context: context, hasObservers: hasObservers,
			)
		}
	}

	private func add(_ members: [DeclSyntax], to nominal: Nominal, module: Module, isExtension: Bool, isGenerated: Bool) {
		let inside = context(module, nominal)
		for member in members {
			if let type = TypeDeclaration(member) {
				if let nested = nominal.nested(type.name, from: module) {
					fill(nested, type, isGenerated: isGenerated)
				}
			} else if let syntax = member.as(InitializerDeclSyntax.self) {
				let code = lowering.initializer(syntax, inside)
				code.isGenerated = isGenerated
				code.isWritten = !isGenerated
				nominal.initializers.append(code)
				if isGenerated {
					let unused = UnusedParameters(viewMode: .sourceAccurate)
					unused.walk(syntax)
					nominal.unusedParameters += unused.found
				}
				if !isExtension {
					nominal.hasOwnInitializer = true
				}
			} else if let syntax = member.as(FunctionDeclSyntax.self) {
				let code = lowering.function(syntax, inside)
				code.isGenerated = isGenerated
				code.isWritten = !isGenerated
				if code.isStatic {
					nominal.staticFunctions[code.name, default: []].append(code)
				} else {
					nominal.functions[code.name, default: []].append(code)
				}
			} else if let variable = member.as(VariableDeclSyntax.self) {
				if nominal.kind == .proto, !isExtension {
					continue
				}
				let isStatic = variable.modifiers.contains { ["static", "class"].contains($0.name.text) }
				for property in stored(variable, inside) {
					if isStatic {
						nominal.staticStored[property.name] = property
					} else {
						nominal.stored.append(property)
					}
				}
				for binding in variable.bindings {
					guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.plain, let accessors = binding.accessorBlock?.accessors else { continue }
					let body: CodeBlockItemListSyntax? = switch accessors {
					case let .getter(items): items
					case let .accessors(list): list.first { $0.accessorSpecifier.text == "get" }?.body?.statements
					}
					guard let body else { continue }
					let code = lowering.getter(name, body, binding.typeAnnotation.map { TypeExpression($0.type) }, inside)
					if isStatic {
						nominal.staticComputed[name] = code
					} else {
						nominal.computed[name] = code
					}
				}
			} else if let syntax = member.as(EnumCaseDeclSyntax.self) {
				for element in syntax.elements {
					nominal.cases[element.name.plain] = element.parameterClause?.parameters.map { ($0.firstName?.plain, TypeExpression($0.type)) } ?? []
				}
			}
		}
	}

	// MARK: What SafeDI's macros say

	struct Property {
		enum Kind { case instantiated, received, forwarded }
		let kind: Kind
		let label: String
		let type: TypeExpression
		let fulfilledByType: String?
		let renamedFrom: (label: String, type: TypeExpression)?
		let onlyIfAvailable: Bool
		/// SafeDI tells `@Sendable () -> Void` from `() -> Void`: a property that receives only what is available gets nothing from the other one.
		var isSendableClosure = false
		var receivesSendableClosure = false
	}

	final class Instantiable {
		let nominal: Nominal
		let context: TypeContext
		var properties: [Property] = []
		var additionalTypes: [TypeExpression] = []
		var isRoot = false
		var generatesTree = false
		var isMockOnly = false
		var isExtension: Bool
		/// Its own `static func instantiate` takes values, which nothing shows on the finished object.
		var receivesUnseen: [Property] = []
		init(nominal: Nominal, context: TypeContext, isExtension: Bool) {
			self.nominal = nominal
			self.context = context
			self.isExtension = isExtension
		}
	}

	/// Whether a type, optional or not, is a closure any thread may call.
	private static func isSendableClosure(_ type: String) -> Bool {
		type.drop { $0 == "(" || $0.isWhitespace }.split(whereSeparator: \.isWhitespace).prefix { $0.hasPrefix("@") }.contains("@Sendable")
	}

	private func types(_ expression: ExprSyntax) -> [TypeExpression] {
		if let array = expression.as(ArrayExprSyntax.self) {
			return array.elements.flatMap { types($0.expression) }
		}
		if let member = expression.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "self", let base = member.base {
			if let tuple = base.as(TupleExprSyntax.self), tuple.elements.count == 1, let only = tuple.elements.first {
				return [type(only.expression)]
			}
			return [type(base)]
		}
		return []
	}

	/// The type before `.self`, which the parser often reads as an expression.
	private func type(_ expression: ExprSyntax) -> TypeExpression {
		var parser = Parser(expression.trimmedDescription)
		return .init(TypeSyntax.parse(from: &parser))
	}

	private func note(_ attributes: AttributeListSyntax, on nominal: Nominal, members: [DeclSyntax], isExtension: Bool, module: Module) {
		guard let attribute = attributes.lazy.compactMap({ $0.as(AttributeSyntax.self) }).first(where: { $0.attributeName.trimmedDescription == "Instantiable" }) else { return }
		let instantiable = Instantiable(nominal: nominal, context: context(module, nominal), isExtension: isExtension)
		if case let .argumentList(arguments)? = attribute.arguments {
			for argument in arguments {
				let isTrue = argument.expression.trimmedDescription == "true"
				switch argument.label?.text {
				case "isRoot": instantiable.isRoot = isTrue
				case "generateDependencyTree": instantiable.generatesTree = isTrue
				case "mockOnly": instantiable.isMockOnly = isTrue
				case "fulfillingAdditionalTypes": instantiable.additionalTypes = types(argument.expression)
				default: break
				}
			}
		}
		if instantiable.isMockOnly {
			return
		}
		nominal.isInstantiable = true
		for member in members {
			if isExtension, let function = member.as(FunctionDeclSyntax.self), function.name.text == "instantiate" {
				// SafeDI goes by the inner name, and a parameter with a default value isn't a dependency.
				for parameter in function.signature.parameterClause.parameters where parameter.defaultValue == nil {
					instantiable.receivesUnseen.append(.init(kind: .received, label: (parameter.secondName ?? parameter.firstName).plain, type: .init(parameter.type), fulfilledByType: nil, renamedFrom: nil, onlyIfAvailable: false))
				}
			}
			guard let variable = member.as(VariableDeclSyntax.self), let binding = variable.bindings.first, let name = binding.pattern.as(IdentifierPatternSyntax.self), let annotation = binding.typeAnnotation else { continue }
			for case let decorator? in variable.attributes.map({ $0.as(AttributeSyntax.self) }) {
				let kind: Property.Kind
				switch decorator.attributeName.trimmedDescription {
				case "Instantiated": kind = .instantiated
				case "Received": kind = .received
				case "Forwarded": kind = .forwarded
				default: continue
				}
				var fulfilledByType: String?, from: String?, ofType: TypeExpression?, onlyIfAvailable = false
				let isSendableClosure = Self.isSendableClosure(annotation.type.trimmedDescription)
				var receivesSendableClosure = isSendableClosure
				if case let .argumentList(arguments)? = decorator.arguments {
					for argument in arguments {
						let text = argument.expression.as(StringLiteralExprSyntax.self)?.segments.trimmedDescription
						switch argument.label?.text {
						case "fulfilledByType": fulfilledByType = text
						case "fulfilledByDependencyNamed": from = text
						case "ofType":
							ofType = types(argument.expression).first
							receivesSendableClosure = Self.isSendableClosure(argument.expression.trimmedDescription)
						case "onlyIfAvailable": onlyIfAvailable = argument.expression.trimmedDescription == "true"
						default: break
						}
					}
				}
				let type = TypeExpression(annotation.type)
				instantiable.properties.append(.init(kind: kind, label: name.identifier.plain, type: type, fulfilledByType: fulfilledByType, renamedFrom: from.map { ($0, ofType ?? type) }, onlyIfAvailable: onlyIfAvailable, isSendableClosure: isSendableClosure, receivesSendableClosure: receivesSendableClosure))
			}
		}
		instantiables.append(instantiable)
	}

	// MARK: Finding types

	enum Resolved {
		case nominal(Nominal, [TypeUse], bindings: [String: TypeUse])
		/// SafeDI's own types, and the platform's.
		case outside(String, [TypeExpression], TypeContext)
		case use(TypeUse)
	}

	static let wrappers: Set<String> = ["Instantiator", "SendableInstantiator", "ErasedInstantiator", "SendableErasedInstantiator", "LazilyInstantiated", "SendableLazilyInstantiated"]

	/// What a type name means where it's written, or nil if nothing of the app declares it.
	func resolve(_ expression: TypeExpression, _ context: TypeContext, _ bindings: [String: TypeUse] = [:]) throws -> Resolved? {
		guard case let .named(path) = expression.withoutOptional, let first = path.first else { return nil }
		var rest = path.dropFirst()
		var found: Resolved?
		if let bound = bindings[first.name] {
			found = .use(bound)
		} else {
			var place = context.nominal
			while let nominal = place, found == nil {
				if let nested = nominal.nested(first.name, from: context.module) {
					found = .nominal(nested, uses(first.arguments, context, bindings), bindings: bindings)
				} else if let alias = nominal.aliases[first.name] {
					found = .use(alias)
				} else if !nominal.isFunction, first.name == "Self" || nominal.name == first.name {
					found = .nominal(nominal, uses(first.arguments, context, bindings), bindings: bindings)
				} else if nominal.genericNames.contains(first.name) {
					return .outside(first.name, [], context)
				}
				place = nominal.outer
			}
			if found == nil {
				found = try global(first, context, bindings)
			}
			if found == nil, let module = modules.first(where: { $0.name == first.name }), let second = rest.first {
				rest = rest.dropFirst()
				if let type = module.types[second.name] {
					found = .nominal(type, uses(second.arguments, context, bindings), bindings: bindings)
				} else if let alias = module.aliases[second.name] {
					found = .use(alias)
				}
			}
			if found == nil, first.name == "SafeDI" || first.name == "Swift" || first.name == "Foundation", let second = rest.first {
				return .outside(second.name, second.arguments, context)
			}
			if found == nil {
				return path.count == 1 ? .outside(first.name, first.arguments, context) : .outside(expression.text, [], context)
			}
		}
		for step in rest {
			while case let .use(use)? = found {
				found = try resolve(use.expression, use.context, use.bindings)
			}
			guard case let .nominal(nominal, _, _)? = found else { return .outside(expression.text, [], context) }
			if let nested = nominal.nested(step.name, from: context.module) {
				found = .nominal(nested, uses(step.arguments, context, bindings), bindings: bindings)
			} else if let alias = nominal.aliases[step.name] {
				found = .use(alias)
			} else {
				return .outside(expression.text, [], context)
			}
		}
		var steps = 0
		while case let .use(use)? = found {
			steps += 1
			if steps > 50 {
				throw NotRead("type \(expression.text) goes round in a circle")
			}
			guard case .named = use.expression.withoutOptional else { return found }
			found = try resolve(use.expression, use.context, use.bindings)
		}
		if case let .nominal(nominal, arguments, _)? = found, !nominal.genericNames.isEmpty, arguments.count == nominal.genericNames.count {
			return .nominal(nominal, arguments, bindings: Dictionary(zip(nominal.genericNames, arguments), uniquingKeysWith: { first, _ in first }))
		}
		return found
	}

	private func uses(_ arguments: [TypeExpression], _ context: TypeContext, _ bindings: [String: TypeUse]) -> [TypeUse] {
		arguments.map { TypeUse(expression: $0, context: context, bindings: bindings) }
	}

	private func global(_ step: (name: String, arguments: [TypeExpression]), _ context: TypeContext, _ bindings: [String: TypeUse]) throws -> Resolved? {
		let here = context.module
		func type(in module: Module) -> Resolved? {
			if let type = module.types[step.name] {
				return .nominal(type, uses(step.arguments, context, bindings), bindings: bindings)
			}
			if let alias = module.aliases[step.name] {
				return .use(alias)
			}
			return nil
		}
		if let found = type(in: here) {
			return found
		}
		if let name = here.importedTypes[step.name], let module = modules.first(where: { $0.name == name }), let found = type(in: module) {
			return found
		}
		if Self.wrappers.contains(step.name) {
			return nil
		}
		func sees(_ found: [Module]) -> [Module] {
			let seen = found.filter { $0.types[step.name]?.isSeenOutside ?? true }
			return seen.isEmpty ? found : seen
		}
		let candidates = sees(modules.filter { here.imports.contains($0.name) && ($0.types[step.name] != nil || $0.aliases[step.name] != nil) })
		if candidates.count > 1 {
			throw NotRead("type \(step.name) of several modules")
		}
		if let only = candidates.first {
			return type(in: only)
		}
		// Texts are often kept without their import lines.
		let others = sees(modules.filter { $0.types[step.name] != nil || $0.aliases[step.name] != nil })
		if others.count > 1 {
			throw NotRead("type \(step.name) of several modules")
		}
		return others.first.flatMap(type(in:))
	}

	/// The type as it's written once every alias is replaced, for the place it's used at.
	func expanded(_ use: TypeUse) throws -> TypeUse {
		var use = use
		for _ in 0..<50 {
			if case let .optional(wrapped) = use.expression {
				use = use.with(wrapped); continue
			}
			guard case .named = use.expression, case let .use(next)? = try resolve(use.expression, use.context, use.bindings) else {
				// An alias of another name is followed by `resolve` itself; one of a closure or tuple comes back as a use.
				return use
			}
			use = next
		}
		return use
	}
}

/// Finds the parameters that an initializer, or a function inside it, takes and never reads.
private final class UnusedParameters: SyntaxVisitor {
	private(set) var found: [String] = []

	private func look(_ function: String, _ signature: FunctionSignatureSyntax, _ body: CodeBlockSyntax?) {
		guard let body else { return }
		let names = Names(viewMode: .sourceAccurate)
		names.walk(body)
		found += signature.parameterClause.parameters.map { ($0.secondName ?? $0.firstName).plain }.filter { $0 != "_" && !names.read.contains($0) }.map { "\(function)(\($0))" }
	}

	override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
		look("init", node.signature, node.body)
		return .visitChildren
	}

	override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
		look(node.name.plain, node.signature, node.body)
		return .visitChildren
	}

	private final class Names: SyntaxVisitor {
		private(set) var read: Set<String> = []

		override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
			read.insert(node.baseName.plain)
			return .visitChildren
		}
	}
}
