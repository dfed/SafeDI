import SwiftSyntax

/// What the reader can't follow. An app that needs it is reported as not read, never as right.
struct NotRead: Error, CustomStringConvertible {
	let description: String
	init(_ description: String) {
		self.description = description
	}
}

/// The app would trap or never return at run time.
struct Crash: Error, CustomStringConvertible {
	let description: String
	init(_ description: String) {
		self.description = description
	}
}

/// A type as written, without the attributes that don't matter for values.
indirect enum TypeExpression {
	case named([(name: String, arguments: [TypeExpression])])
	case function([TypeExpression], TypeExpression)
	case optional(TypeExpression)
	case tuple([(label: String?, type: TypeExpression)])
	case collection([TypeExpression])
	case unknown(String)

	var withoutOptional: TypeExpression {
		switch self {
		case let .optional(wrapped): wrapped.withoutOptional
		case let .tuple(elements) where elements.count == 1: elements[0].type.withoutOptional
		case .named, .function, .tuple, .collection, .unknown: self
		}
	}
}

/// Where a type name is looked up: the types around the code, then its module, then the modules it imports.
final class TypeContext {
	let module: Module
	let nominal: Nominal?
	let parent: TypeContext?
	/// The generic parameters of the function the code stands in.
	var genericNames: Set<String> = []
	/// Types declared inside a function.
	var localTypes: [String: Nominal] = [:]

	init(module: Module, nominal: Nominal?, parent: TypeContext?) {
		self.module = module
		self.nominal = nominal
		self.parent = parent
	}
}

/// A type with the place it was written at, so that its names can be resolved.
struct TypeUse {
	let expression: TypeExpression
	let context: TypeContext
	var bindings: [String: TypeUse] = [:]
	func with(_ expression: TypeExpression) -> TypeUse {
		TypeUse(expression: expression, context: context, bindings: bindings)
	}
}

final class Module {
	let name: String
	var types: [String: Nominal] = [:]
	var aliases: [String: TypeUse] = [:]
	var functions: [String: [Code]] = [:]
	var variables: [String: StoredProperty] = [:]
	var variableValues: [String: Value] = [:]
	var imports: [String] = []
	/// `import class Red.Badge`: the name means that module's type.
	var importedTypes: [String: String] = [:]
	init(name: String) {
		self.name = name
	}
}

struct StoredProperty {
	let name: String
	let type: TypeExpression?
	let initial: Expression?
	let initialCode: Code?
	let isLazy: Bool
	let isLet: Bool
	let context: TypeContext
	let hasObservers: Bool
}

final class Nominal {
	enum Kind { case structure, reference, enumeration, proto }
	let name: String
	let module: Module
	let outer: Nominal?
	let kind: Kind
	var genericNames: [String]
	var nested: [String: Nominal] = [:]
	/// What extensions in other modules nest under a name that is taken: each module sees its own.
	private var nestedElsewhere: [String: Nominal] = [:]
	/// The types a function declares inside itself stand in one of these, which isn't a type.
	var isFunction = false

	func nest(_ type: Nominal) {
		if let known = nested[type.name], known.module !== type.module {
			nestedElsewhere[type.module.name + " " + type.name] = type
		} else {
			nested[type.name] = type
		}
	}

	func nested(_ name: String, from module: Module) -> Nominal? {
		nestedElsewhere[module.name + " " + name] ?? nested[name]
	}

	var aliases: [String: TypeUse] = [:]
	var inherited: [TypeUse] = []
	var stored: [StoredProperty] = []
	var staticStored: [String: StoredProperty] = [:]
	var staticValues: [String: Value] = [:]
	var computed: [String: Code] = [:]
	var staticComputed: [String: Code] = [:]
	var functions: [String: [Code]] = [:]
	var staticFunctions: [String: [Code]] = [:]
	var initializers: [Code] = []
	/// An initializer in the type's own declaration takes the memberwise one away.
	var hasOwnInitializer = false
	/// What initializers that SafeDI wrote take and never name again, by parameter.
	var unusedParameters: [String] = []
	var cases: [String: [(label: String?, type: TypeExpression)]] = [:]
	var rawCases: [String] = []
	/// Built by SafeDI: the walk goes into it, and generated code passes it on unopened.
	var isInstantiable = false
	/// Code in another module can name it.
	var isSeenOutside = false

	init(name: String, module: Module, outer: Nominal?, kind: Kind, genericNames: [String]) {
		self.name = name
		self.module = module
		self.outer = outer
		self.kind = kind
		self.genericNames = genericNames
	}

	var qualifiedName: String {
		(outer.map(\.qualifiedName) ?? module.name) + "." + name
	}
}

struct Parameter {
	let label: String?
	let slot: Int
	let name: String
	let type: TypeExpression?
	let initial: Expression?
	let isAutoclosure: Bool
	let isVariadic: Bool
	/// `{ (a, b) in … }` over one tuple is the only other pattern, which the parser gives as two parameters.
}

/// A function, an initializer, a closure or a getter, with every name in it resolved.
final class Code {
	let identifier: Int
	let name: String
	let context: TypeContext
	var parameters: [Parameter] = []
	var body: [Statement] = []
	var slotCount = 0
	var returnType: TypeExpression?
	var isStatic = false
	var isFailable = false
	var isGenerated = false
	/// An app's own function or initializer, but not the closures in it.
	var isWritten = false
	var isPublic = false
	var genericNames: [String] = []
	var captures: [(slot: Int, value: Expression)] = []

	/// What the code mentions of the frames around it. `depth` counts frames outwards from its own.
	var references: Set<Reference> = []
	var functionReferences: [(depth: Int, code: Code)] = []
	var closures: [Code] = []
	var mentionsSelf = false
	private var foundFree: Free?

	init(identifier: Int, name: String, context: TypeContext) {
		self.identifier = identifier
		self.name = name
		self.context = context
	}

	struct Reference: Hashable { let depth: Int, slot: Int }
	struct Free {
		var variables: [Reference] = []
		var functions: [(depth: Int, code: Code)] = []
		var mentionsSelf = false
	}

	/// What the code can reach of the frame it's created in (depth 0) and the ones around that, through the functions it calls too.
	var free: Free {
		if let foundFree {
			return foundFree
		}
		var variables: Set<Reference> = [], functions: [String: (Int, Code)] = [:], usesSelf = false
		var visited: Set<Reference> = []
		var pending: [(code: Code, level: Int)] = [(self, 1)]
		while let (code, level) = pending.popLast() {
			guard visited.insert(Reference(depth: level, slot: code.identifier)).inserted else { continue }
			usesSelf = usesSelf || code.mentionsSelf
			for reference in code.references where reference.depth >= level {
				variables.insert(Reference(depth: reference.depth - level, slot: reference.slot))
			}
			for closure in code.closures {
				pending.append((closure, level + 1))
			}
			for (depth, function) in code.functionReferences {
				if depth >= level {
					functions["\(depth - level) \(function.identifier)"] = (depth - level, function)
				} else {
					pending.append((function, level - depth + 1))
				}
			}
		}
		let result = Free(
			variables: variables.sorted { ($0.depth, $0.slot) < ($1.depth, $1.slot) },
			functions: functions.values.sorted { ($0.0, $0.1.identifier) < ($1.0, $1.1.identifier) }.map { (depth: $0.0, code: $0.1) },
			mentionsSelf: usesSelf,
		)
		foundFree = result
		return result
	}
}

struct Argument {
	let label: String?
	let value: Expression
	let isTrailingClosure: Bool
}

indirect enum Expression {
	case literal(Value)
	case local(depth: Int, slot: Int, name: String)
	case localFunctions([(depth: Int, code: Code)], name: String)
	/// A name that nothing local declares: a member of the type around it, a function or a type.
	case name(String, [TypeExpression])
	case currentSelf
	case member(Expression, String)
	case subscripted(Expression, Expression)
	/// `made[type, default: 0]`: a number that code keeps for each key.
	case count(in: Expression)
	case implicitMember(String)
	case call(Expression, [Argument])
	case closure(Code)
	case tuple([(label: String?, value: Expression)])
	case array([Expression])
	case dictionary([(Expression, Expression)])
	case optionalChaining(Expression)
	/// The whole of `a?.b.c`, which is `nil` as soon as `a` is.
	case chain(Expression)
	case forceUnwrap(Expression)
	case ternary(Expression, Expression, Expression)
	case binary(String, Expression, Expression)
	case not(Expression)
	case cast(Expression, TypeExpression, isConditional: Bool)
	case metatype(Expression)
	case type(TypeExpression)
	case assign(Expression, Expression)
	case discard
	case interpolation([Expression])
	case conditional(Statement)
	case attempt(Expression)
	case notRead(String)
}

enum Condition {
	case expression(Expression)
	case binding(slot: Int?, value: Expression)
}

indirect enum Statement {
	case expression(Expression)
	case bind(slot: Int, type: TypeExpression?, value: Expression)
	case bindTuple([Int?], value: Expression)
	case declare(slot: Int)
	case returning(Expression?)
	case branch([Condition], [Statement], [Statement]?)
	case guarding([Condition], [Statement])
	case choice(Expression, [(patterns: [CasePattern], body: [Statement])])
	case block([Statement])
	case looping([Condition], [Statement])
	case notRead(String)
}

enum CasePattern {
	case otherwise
	case enumeration(String, [Int?])
	case value(Expression)
}

extension String {
	func withoutPrefix(_ prefix: String) -> String {
		hasPrefix(prefix) ? String(dropFirst(prefix.count)) : self
	}
}
