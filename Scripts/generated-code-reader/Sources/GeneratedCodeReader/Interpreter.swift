/// Follows the code of one app: every initializer call makes a new object, every closure keeps the variables it names.
final class Interpreter {
	let program: Program
	private var identifiers = 0
	private var depth = 0
	/// Expressions followed so far, against a limit, so that an app without an end is told from a long one.
	private(set) var steps = 0
	var stepLimit = 200_000_000
	func startOver() {
		steps = 0
	}

	/// How many objects of each type exist.
	private(set) var made: [String: Int] = [:]
	/// Statements of the app's own code that weren't followed, by reason.
	/// Told every value that an initializer is given.
	var watch: ((Value) -> Void)?
	private(set) var passedOver: Set<String> = []
	private var delegating: [Int: Bool] = [:]

	init(_ program: Program) {
		self.program = program
	}

	func next() -> Int {
		identifiers += 1
		return identifiers
	}

	func token(_ name: String, madeFrom source: Token? = nil) -> Value {
		.token(Token(identifier: next(), name: name, source: source))
	}

	private enum Exit: Error { case chainIsNone }
	private enum Flow { case next, returned(Value) }

	// MARK: Frames

	private func frame(_ frame: Frame, _ depth: Int) throws -> Frame {
		var frame = frame
		for _ in 0..<depth {
			guard let parent = frame.parent else { throw NotRead("a name outside every function") }
			frame = parent
		}
		return frame
	}

	private func currentSelf(_ frame: Frame) -> Value? {
		var place: Frame? = frame
		while let frame = place {
			if let found = frame.currentSelf {
				return found
			}
			place = frame.parent
		}
		return nil
	}

	private func use(_ type: TypeExpression?, _ code: Code, _ frame: Frame) -> TypeUse? {
		type.map { TypeUse(expression: $0, context: code.context, bindings: frame.bindings) }
	}

	// MARK: Calling

	/// Which argument goes to which parameter, or nil where the labels don't fit.
	private func match(_ parameters: [Parameter], _ arguments: [Argument]) -> (places: [Int?], defaults: Int)? {
		var places: [Int?] = Array(repeating: nil, count: parameters.count)
		var next = 0, defaults = 0
		for (index, argument) in arguments.enumerated() {
			var found = false
			while next < parameters.count {
				let parameter = parameters[next]
				next += 1
				let fits: Bool = if argument.isTrailingClosure, argument.label == nil {
					Self.isFunction(parameter.type) || !(next < parameters.count)
				} else {
					parameter.label == argument.label
				}
				if fits {
					places[next - 1] = index
					found = true
					break
				}
				guard parameter.initial != nil || parameter.isVariadic else { return nil }
				defaults += 1
			}
			guard found else { return nil }
		}
		for parameter in parameters.dropFirst(next) {
			guard parameter.initial != nil || parameter.isVariadic else { return nil }
			defaults += 1
		}
		return (places, defaults)
	}

	private static func isFunction(_ type: TypeExpression?) -> Bool {
		switch type?.withoutOptional {
		case .function?: true
		case let .named(path)?: path.last?.name == "Builder" || path.count == 1
		case .optional?, .tuple?, .collection?, .unknown?, nil: false
		}
	}

	private func choose(_ candidates: [Code], _ arguments: [Argument], _ name: String, from context: TypeContext, _ frame: Frame, _ caller: Code) throws -> (Code, [Int?])? {
		var fitting = candidates.compactMap { code in match(code.parameters, arguments).map { (code: code, places: $0.places, defaults: $0.defaults) } }
		if fitting.count > 1 {
			let visible = fitting.filter { $0.code.isPublic || $0.code.context.module === context.module }
			if !visible.isEmpty {
				fitting = visible
			}
		}
		if fitting.count > 1, let fewest = fitting.map(\.defaults).min() {
			fitting = fitting.filter { $0.defaults == fewest }
		}
		if fitting.count > 1 {
			// The labels alone don't tell them apart: the kind of each value does, in the cases SafeDI writes.
			let values = try arguments.map { try evaluate($0.value, frame, caller, expected: nil) }
			let typed = fitting.filter { candidate in
				zip(candidate.code.parameters, candidate.places).allSatisfy { parameter, place in
					guard let place, let type = parameter.type else { return true }
					return fits(values[place], TypeUse(expression: type, context: candidate.code.context)) != false
				}
			}
			if typed.count == 1 {
				return (typed[0].code, typed[0].places)
			}
			// SafeDI writes one function twice, for `Sendable` takers and others. Both do the same.
			if name.hasPrefix("__safeDI_giveAway") || name == "__safeDI_shared" {
				return (fitting[0].code, fitting[0].places)
			}
			throw NotRead("several functions fit the call of \(name)")
		}
		return fitting.first.map { ($0.code, $0.places) }
	}

	/// Whether a value is of a type, or nil where the reader can't say.
	private func fits(_ value: Value, _ type: TypeUse) -> Bool? {
		if value.isNone {
			if case .optional = type.expression {
				return true
			} else {
				return nil
			}
		}
		switch type.expression.withoutOptional {
		case .function: if case .closure = value {
				return true
			} else {
				return false
			}
		case .named:
			guard let found = try? program.resolve(type.expression, type.context, type.bindings) else { return nil }
			switch (found, value) {
			case let (.nominal(nominal, types, _), .object(object)):
				guard object.nominal === nominal, !types.isEmpty else { return conforms(object.nominal, to: nominal) }
				for (name, type) in zip(nominal.genericNames, types) {
					guard let own = object.bindings[name], let one = spelled(own), let other = spelled(type) else { return nil }
					if one != other {
						return false
					}
				}
				return true
			case let (.nominal(nominal, _, _), .enumeration(other, _, _)): return other === nominal
			case (.nominal, .builder), (.nominal, .lazy), (.nominal, .closure): return false
			case let (.outside(name, _, _), .builder): return name.contains("Instantiator")
			case let (.outside(name, _, _), .lazy): return name.contains("LazilyInstantiated")
			case let (.outside(name, _, _), .object): return Program.wrappers.contains(name) || ["String", "Int", "Bool", "Double"].contains(name) ? false : nil
			case let (.outside(name, _, _), .string): return name == "String" ? true : nil
			case let (.outside(name, _, _), .integer): return name == "Int" ? true : nil
			default: return nil
			}
		case .optional, .tuple, .collection, .unknown: return nil
		}
	}

	/// A type written out in full, or nil where a generic parameter in it isn't known.
	private func spelled(_ type: TypeUse, _ depth: Int = 0) -> String? {
		guard depth < 30 else { return nil }
		func all(_ parts: [TypeExpression]) -> String? {
			let parts = parts.map { spelled(type.with($0), depth + 1) }
			return parts.contains { $0 == nil } ? nil : "(" + parts.compactMap(\.self).joined(separator: ", ") + ")"
		}
		switch type.expression {
		case let .optional(wrapped): return spelled(type.with(wrapped), depth + 1).map { $0 + "?" }
		case let .function(parameters, returned):
			guard let taken = all(parameters), let given = spelled(type.with(returned), depth + 1) else { return nil }
			return taken + " -> " + given
		case let .tuple(elements): return elements.count == 1 ? spelled(type.with(elements[0].type), depth + 1) : all(elements.map(\.type))
		case let .collection(parts): return all(parts).map { "[" + $0 + "]" }
		case let .unknown(text): return text
		case .named:
			guard let found = try? program.resolve(type.expression, type.context, type.bindings) else { return nil }
			switch found {
			case let .use(next): return spelled(next, depth + 1)
			case let .nominal(nominal, types, _):
				let parts = types.map { spelled($0, depth + 1) }
				return parts.contains { $0 == nil } ? nil : nominal.qualifiedName + "<" + parts.compactMap(\.self).joined(separator: ", ") + ">"
			case let .outside(name, types, context):
				if type.context.genericNames.contains(name) || (type.context.nominal?.genericNames.contains(name) ?? false) {
					return nil
				}
				let parts = types.map { spelled(TypeUse(expression: $0, context: context, bindings: type.bindings), depth + 1) }
				return parts.contains { $0 == nil } ? nil : name + "<" + parts.compactMap(\.self).joined(separator: ", ") + ">"
			}
		}
	}

	private func ancestors(_ nominal: Nominal) -> [Nominal] {
		var found: [Nominal] = [nominal], index = 0
		while index < found.count {
			for use in found[index].inherited {
				if case let .nominal(parent, _, _)? = try? program.resolve(use.expression, use.context), !found.contains(where: { $0 === parent }) {
					found.append(parent)
				}
			}
			index += 1
		}
		return found
	}

	func conforms(_ nominal: Nominal, to other: Nominal) -> Bool {
		ancestors(nominal).contains { $0 === other }
	}

	func superclass(_ nominal: Nominal) -> Nominal? {
		guard nominal.kind == .reference, let first = nominal.inherited.first, case let .nominal(parent, _, _)? = try? program.resolve(first.expression, first.context), parent.kind == .reference else { return nil }
		return parent
	}

	private func argument(_ argument: Expression, for type: TypeUse?, isAutoclosure: Bool, _ frame: Frame, _ caller: Code) throws -> Value {
		if isAutoclosure {
			var returned = type
			if let type, case let .function(_, result) = type.expression.withoutOptional {
				returned = type.with(result)
			}
			return .closure(Closure(identifier: next(), body: .expression(argument, frame, caller), returnType: returned))
		}
		return try evaluate(argument, frame, caller, expected: type)
	}

	/// Calls a function or initializer with arguments as they stand in the caller's code.
	private func invoke(_ code: Code, _ places: [Int?], _ arguments: [Argument], parent: Frame?, currentSelf: Value?, bindings: [String: TypeUse], from frame: Frame, _ caller: Code, returning expected: TypeUse?) throws -> Value {
		let inside = Frame(count: code.slotCount, parent: parent, currentSelf: currentSelf, identifier: next(), bindings: bindings)
		if !code.genericNames.isEmpty, let expected, let returned = code.returnType {
			bind(returned, to: expected, names: code.genericNames, in: inside)
		}
		for (parameter, place) in zip(code.parameters, places) where !code.genericNames.isEmpty {
			// `nearest(Handed.self)` says what the parameter is.
			guard let place, case let .unknown(text)? = parameter.type, let name = code.genericNames.first(where: { text == $0 + ".Type" }), inside.bindings[name] == nil else { continue }
			if case let .metatype(.type(type)) = arguments[place].value {
				inside.bindings[name] = TypeUse(expression: type, context: caller.context, bindings: frame.bindings)
			}
		}
		for (parameter, place) in zip(code.parameters, places) {
			if let place, parameter.isVariadic {
				inside.slots[parameter.slot] = try variadic(arguments[place].value, for: use(parameter.type, code, inside), frame, caller)
			} else if let place {
				let type = use(parameter.type, code, inside)
				inside.slots[parameter.slot] = try argument(arguments[place].value, for: type, isAutoclosure: parameter.isAutoclosure, frame, caller)
			} else if parameter.isVariadic {
				inside.slots[parameter.slot] = .array([])
			} else if let initial = parameter.initial {
				let type = use(parameter.type, code, inside)
				inside.slots[parameter.slot] = try argument(initial, for: type, isAutoclosure: parameter.isAutoclosure, inside, code)
			}
		}
		return try run(code, inside, expected: expected)
	}

	/// Says what a function's generic parameters are, as far as the place that takes its result tells.
	private func bind(_ type: TypeExpression, to use: TypeUse, names: [String], in frame: Frame) {
		switch (type, use.expression) {
		case let (.named(path), .named(other)):
			if path.count == 1, names.contains(path[0].name) {
				if frame.bindings[path[0].name] == nil {
					frame.bindings[path[0].name] = use
				}
				return
			}
			if let mine = path.last, let theirs = other.last, mine.name == theirs.name, mine.arguments.count == theirs.arguments.count {
				for (left, right) in zip(mine.arguments, theirs.arguments) {
					bind(left, to: use.with(right), names: names, in: frame)
				}
			}
		case let (.named(path), _) where path.count == 1 && names.contains(path[0].name):
			if frame.bindings[path[0].name] == nil {
				frame.bindings[path[0].name] = use
			}
		case let (.optional(left), .optional(right)): bind(left, to: use.with(right), names: names, in: frame)
		default: break
		}
	}

	private func run(_ code: Code, _ frame: Frame, expected: TypeUse?) throws -> Value {
		depth += 1
		defer { depth -= 1 }
		if depth > 1_500 {
			throw Crash("calls without an end in \(code.name)")
		}
		let result = use(code.returnType, code, frame) ?? expected
		switch try execute(code.body, frame, code, returning: result) {
		case .next: return .void
		case let .returned(value): return value
		}
	}

	/// Calls a value with finished arguments.
	func call(_ value: Value, _ arguments: [Value]) throws -> Value {
		switch value {
		case let .closure(closure): return try call(closure, arguments)
		case let .token(token):
			if let known = token.members["()"] {
				return known
			}
			let made = self.token(token.name + "()", madeFrom: token)
			token.members["()"] = made
			return made
		case .none: throw Crash("a call of nil")
		default: throw NotRead("a call of something that isn't a function")
		}
	}

	func call(_ closure: Closure, _ arguments: [Value]) throws -> Value {
		switch closure.body {
		case let .madeUp(value): return value
		case let .inventing(_, make): return try make()
		case let .overriding(_, make): return try make(Self.spread(arguments, over: nil))
		case let .opening(builder): return try call(builder.closure, arguments)
		case let .expression(expression, frame, code):
			return try evaluate(expression, frame, code, expected: closure.returnType)
		case let .code(code, parent):
			let frame = Frame(count: code.slotCount, parent: parent, currentSelf: nil, identifier: next(), bindings: parent?.bindings ?? [:])
			for (slot, value) in closure.captured {
				frame.slots[slot] = value
			}
			try fill(code, frame, arguments)
			return try run(code, frame, expected: closure.returnType)
		case let .reference(codes, parent, currentSelf):
			let count = Self.spread(arguments, over: nil).count
			guard let code = codes.count == 1 ? codes[0] : codes.first(where: { $0.parameters.count == count }) else { throw NotRead("an overloaded function as a value") }
			let frame = Frame(count: code.slotCount, parent: parent, currentSelf: currentSelf, identifier: next(), bindings: parent?.bindings ?? [:])
			try fill(code, frame, arguments)
			return try run(code, frame, expected: closure.returnType)
		case let .initializer(nominal, types):
			let values = Self.spread(arguments, over: nil)
			let candidates = nominal.initializers.filter { $0.parameters.count == values.count }
			guard candidates.count == 1 else { throw NotRead("an initializer of \(nominal.name) as a value") }
			let object = Object(identifier: next(), nominal: nominal)
			let bindings = Dictionary(zip(nominal.genericNames, types), uniquingKeysWith: { first, _ in first })
			let frame = Frame(count: candidates[0].slotCount, parent: nil, currentSelf: .object(object), identifier: next(), bindings: bindings)
			try fill(candidates[0], frame, arguments)
			return try initialize(object, candidates[0], frame)
		}
	}

	/// A tuple handed to a closure with several parameters goes to them one by one.
	private static func spread(_ arguments: [Value], over count: Int?) -> [Value] {
		guard arguments.count == 1 else { return arguments }
		if case .void = arguments[0], count != 1 {
			return []
		}
		if case let .tuple(elements) = arguments[0], count.map({ $0 == elements.count }) ?? true {
			return elements.map(\.value)
		}
		return arguments
	}

	private func fill(_ code: Code, _ frame: Frame, _ arguments: [Value]) throws {
		var arguments = code.parameters.count == arguments.count ? arguments : Self.spread(arguments, over: code.parameters.count)
		if arguments.isEmpty, code.parameters.count == 1 {
			arguments = [.void]
		}
		guard arguments.count >= code.parameters.count else { throw NotRead("a closure called with too few values") }
		for (parameter, value) in zip(code.parameters, arguments) {
			frame.slots[parameter.slot] = value
		}
	}

	func read(_ lazy: LazyValue) throws -> Value {
		switch lazy.state {
		case let .read(value): return value
		case .reading: throw Crash("a lazy value reads itself")
		case .unread:
			lazy.state = .reading
			do {
				let value = try call(lazy.closure, [])
				lazy.state = .read(value)
				return value
			} catch {
				lazy.state = .unread
				throw error
			}
		}
	}

	// MARK: Making objects

	private func delegates(_ code: Code) -> Bool {
		if let known = delegating[code.identifier] {
			return known
		}
		func delegates(_ statements: [Statement]) -> Bool {
			statements.contains { statement in
				switch statement {
				case let .expression(.call(.member(.currentSelf, name), _)), let .returning(.call(.member(.currentSelf, name), _)?): name == "init"
				case .expression(.assign(.currentSelf, _)): true
				case let .branch(_, then, otherwise): delegates(then) || delegates(otherwise ?? [])
				case let .block(inner), let .looping(_, inner): delegates(inner)
				case .expression, .returning, .bind, .bindTuple, .declare, .guarding, .choice, .notRead: false
				}
			}
		}
		let result = delegates(code.body)
		delegating[code.identifier] = result
		return result
	}

	private func initialValues(_ object: Object, _ nominal: Nominal, _ bindings: [String: TypeUse]) throws {
		for property in nominal.stored where !property.isLazy {
			if let code = property.initialCode {
				object.fields[property.name] = try run(code, Frame(count: code.slotCount, parent: nil, currentSelf: .object(object), identifier: next(), bindings: bindings), expected: nil)
			} else if !property.isLet, case .optional? = property.type, object.fields[property.name] == nil {
				object.fields[property.name] = Value.none
			}
		}
	}

	/// Runs an initializer whose arguments already stand in the frame.
	private func initialize(_ object: Object, _ code: Code, _ frame: Frame) throws -> Value {
		guard let nominal = code.context.nominal else { throw NotRead("an initializer outside a type") }
		let isWhole = !delegates(code)
		if isWhole {
			try initialValues(object, nominal, frame.bindings)
		}
		let result = try run(code, frame, expected: nil)
		if code.isFailable, result.isNone {
			return .none
		}
		if isWhole, let parent = superclass(nominal), parent.stored.contains(where: { object.fields[$0.name] == nil && !$0.isLazy }) || parent.stored.isEmpty {
			// `super.init()` may be left out where it takes nothing.
			if let plain = parent.initializers.first(where: { $0.parameters.allSatisfy { $0.initial != nil } }), object.fields.isEmpty || parent.stored.contains(where: { object.fields[$0.name] == nil }) {
				_ = try invoke(plain, plain.parameters.map { _ in nil }, [], parent: nil, currentSelf: .object(object), bindings: [:], from: frame, code, returning: nil)
			} else {
				try initialValues(object, parent, [:])
			}
		}
		return .object(object)
	}

	/// One argument of a parameter with `...`; more than one isn't read.
	private func variadic(_ given: Expression, for type: TypeUse?, _ frame: Frame, _ caller: Code) throws -> Value {
		try .array([argument(given, for: type, isAutoclosure: false, frame, caller)])
	}

	private func construct(_ nominal: Nominal, _ bindings: [String: TypeUse], _ arguments: [Argument], _ frame: Frame, _ caller: Code) throws -> Value {
		let object = Object(identifier: next(), nominal: nominal)
		object.bindings = bindings.filter { nominal.genericNames.contains($0.key) }
		let value = try construct(object, nominal, bindings, arguments, frame, caller)
		made[nominal.name, default: 0] += 1
		return value
	}

	private func construct(_ object: Object, _ nominal: Nominal, _ bindings: [String: TypeUse], _ arguments: [Argument], _ frame: Frame, _ caller: Code) throws -> Value {
		if nominal.kind == .proto {
			throw NotRead("an initializer of a protocol")
		}
		if let (code, places) = try choose(nominal.initializers, arguments, nominal.name + ".init", from: caller.context, frame, caller) {
			let inside = Frame(count: code.slotCount, parent: nil, currentSelf: .object(object), identifier: next(), bindings: bindings)
			for (parameter, place) in zip(code.parameters, places) {
				let type = use(parameter.type, code, inside)
				if let place, parameter.isVariadic {
					inside.slots[parameter.slot] = try variadic(arguments[place].value, for: type, frame, caller)
				} else if let place {
					inside.slots[parameter.slot] = try argument(arguments[place].value, for: type, isAutoclosure: parameter.isAutoclosure, frame, caller)
				} else if parameter.isVariadic {
					inside.slots[parameter.slot] = .array([])
				} else if let initial = parameter.initial {
					inside.slots[parameter.slot] = try argument(initial, for: type, isAutoclosure: parameter.isAutoclosure, inside, code)
				}
			}
			// SafeDI's own wrappers only carry a value on, so one that ends in a wrapper has reached nobody.
			if let watch, !nominal.name.hasPrefix("__safeDI_") {
				for parameter in code.parameters {
					if let value = inside.slots[parameter.slot] {
						watch(value)
					}
				}
			}
			return try initialize(object, code, inside)
		}
		if !nominal.hasOwnInitializer {
			if nominal.kind == .structure {
				let fields = nominal.stored.filter { !($0.isLet && $0.initialCode != nil) }
				let parameters = fields.enumerated().map { index, field in
					Parameter(label: field.name, slot: index, name: field.name, type: field.type, initial: field.initialCode != nil || (!field.isLet && Self.isOptional(field.type)) ? .literal(.none) : nil, isAutoclosure: false, isVariadic: false)
				}
				if let (places, _) = match(parameters, arguments) {
					for (field, place) in zip(fields, places) {
						guard let place else { continue }
						let type = field.type.map { TypeUse(expression: $0, context: field.context, bindings: bindings) }
						object.fields[field.name] = try evaluate(arguments[place].value, frame, caller, expected: type)
					}
					for property in nominal.stored where object.fields[property.name] == nil {
						if let code = property.initialCode {
							object.fields[property.name] = try run(code, Frame(count: code.slotCount, parent: nil, currentSelf: .object(object), identifier: next(), bindings: bindings), expected: nil)
						} else {
							object.fields[property.name] = Value.none
						}
					}
					return .object(object)
				}
			} else if nominal.kind == .reference {
				if let parent = superclass(nominal), !parent.initializers.isEmpty {
					try initialValues(object, nominal, bindings)
					return try construct(object, parent, [:], arguments, frame, caller)
				}
				if arguments.isEmpty {
					try initialValues(object, nominal, bindings)
					if let parent = superclass(nominal) {
						try initialValues(object, parent, [:])
					}
					return .object(object)
				}
			}
		}
		throw NotRead("no initializer of \(nominal.name) fits (\(arguments.map { ($0.label ?? "_") + ":" }.joined()))")
	}

	private static func isOptional(_ type: TypeExpression?) -> Bool {
		if case .optional? = type {
			true
		} else {
			false
		}
	}

	private func wrap(_ name: String, _ types: [TypeExpression], _ context: TypeContext, _ bindings: [String: TypeUse], _ arguments: [Argument], _ frame: Frame, _ caller: Code) throws -> Value {
		guard arguments.count == 1 else { throw NotRead("\(name) made of \(arguments.count) values") }
		let returned: TypeUse? = types.last.map { TypeUse(expression: $0, context: context, bindings: bindings) }
		let function = returned.map { $0.with(.function([], $0.expression)) }
		let value = try evaluate(arguments[0].value, frame, caller, expected: function)
		guard case let .closure(closure) = value else {
			if case let .token(source) = value {
				return token(name, madeFrom: source)
			}
			throw NotRead("\(name) made of something that isn't a closure")
		}
		return name.contains("Lazily") ? .lazy(LazyValue(identifier: next(), closure: closure)) : .builder(Builder(identifier: next(), closure: closure))
	}

	/// Makes a value of a named type, whoever declares it.
	private func make(_ found: Program.Resolved, _ arguments: [Argument], _ frame: Frame, _ caller: Code, expected: TypeUse?) throws -> Value {
		switch found {
		case let .nominal(nominal, types, bindings):
			// `.init(…)` leaves the generic arguments out where the place says them.
			// Names of the type around the call aren't this type's own, though they may be spelled alike.
			var bindings = types.isEmpty ? bindings.filter { !nominal.genericNames.contains($0.key) } : bindings
			if types.isEmpty, !nominal.genericNames.isEmpty, let expected, case let .nominal(other, _, known)? = try program.resolve(expected.expression, expected.context, expected.bindings), other === nominal {
				bindings = known
			}
			// `Configured(configuration: handed)` in a function that is generic over what's handed.
			if types.isEmpty, nominal.genericNames.count == 1, bindings[nominal.genericNames[0]] == nil, nominal.name.hasSuffix("Configured"), caller.genericNames.count == 1, let known = frame.bindings[caller.genericNames[0]] {
				bindings[nominal.genericNames[0]] = known
			}
			return try construct(nominal, bindings, arguments, frame, caller)
		case let .outside(name, types, context):
			if Program.wrappers.contains(name) {
				if types.isEmpty, let expected, case let .outside(other, known, place)? = try program.resolve(expected.expression, expected.context, expected.bindings), other == name {
					return try wrap(name, known, place, expected.bindings, arguments, frame, caller)
				}
				return try wrap(name, types, context, frame.bindings, arguments, frame, caller)
			}
			return try builtIn(name, arguments, frame, caller)
		case let .use(use): throw NotRead("a value of type \(use.expression.text) made by name")
		}
	}

	private func builtIn(_ name: String, _ arguments: [Argument], _ frame: Frame, _ caller: Code) throws -> Value {
		switch name {
		case "print", "debugPrint", "assert", "precondition":
			return .void
		case "fatalError", "preconditionFailure":
			throw Crash(name)
		case "UInt64", "UInt", "UInt32", "Int64":
			guard arguments.count == 1, case let .integer(number) = try evaluate(arguments[0].value, frame, caller, expected: nil) else { throw NotRead("\(name) of something else") }
			return .integer(number)
		case "UUID", "Date", "Probe", "NSObject", "ObservableObject", "Data", "NSLock", "OSAllocatedUnfairLock", "Mutex":
			for argument in arguments {
				_ = try evaluate(argument.value, frame, caller, expected: nil)
			}
			return token(name)
		case "String", "Int", "Double", "Bool", "Optional", "Array", "Set", "Dictionary":
			if arguments.isEmpty {
				switch name {
				case "String": return .string("")
				case "Int": return .integer(0)
				case "Double": return .number(0)
				case "Bool": return .boolean(false)
				default: return .array([])
				}
			}
			if arguments.count == 1, arguments[0].label == nil {
				let value = try evaluate(arguments[0].value, frame, caller, expected: nil)
				if name == "Optional" {
					return value
				}
				if name == "Double", case let .integer(number) = value {
					return .number(Double(number))
				}
				if name == "String", case let .integer(number) = value {
					return .string("\(number)")
				}
				return value
			}
			throw NotRead("\(name) made of several values")
		default:
			throw NotRead("nothing named \(name)")
		}
	}

	// MARK: Statements

	private func execute(_ statements: [Statement], _ frame: Frame, _ code: Code, returning: TypeUse?) throws -> Flow {
		for statement in statements {
			switch statement {
			case let .expression(expression):
				try readable(statement, code) { _ = try evaluate(expression, frame, code, expected: nil) }
			case let .bind(slot, type, value):
				frame.slots[slot] = try evaluate(value, frame, code, expected: use(type, code, frame))
			case let .bindTuple(slots, value):
				guard case let .tuple(elements) = try evaluate(value, frame, code, expected: nil), elements.count == slots.count else { throw NotRead("a tuple taken apart") }
				for (slot, element) in zip(slots, elements) {
					if let slot {
						frame.slots[slot] = element.value
					}
				}
			case .declare: continue
			case let .returning(expression):
				guard let expression else { return .returned(.void) }
				return .returned(try evaluate(expression, frame, code, expected: returning))
			case let .branch(conditions, then, otherwise):
				var taken: [Statement] = []
				try readable(statement, code) { taken = try holds(conditions, frame, code) ? then : otherwise ?? [] }
				if case let .returned(value) = try execute(taken, frame, code, returning: returning) {
					return .returned(value)
				}
			case let .guarding(conditions, otherwise):
				if try !holds(conditions, frame, code) {
					return try execute(otherwise, frame, code, returning: returning)
				}
			case let .choice(subject, cases):
				let value = try evaluate(subject, frame, code, expected: nil)
				for (patterns, body) in cases where try patterns.contains(where: { try matches($0, value, frame, code) }) {
					if case let .returned(value) = try execute(body, frame, code, returning: returning) {
						return .returned(value)
					}
					break
				}
			case let .looping(conditions, inner):
				while try holds(conditions, frame, code) {
					steps += 1
					if steps > stepLimit {
						throw NotRead("more than \(stepLimit) steps")
					}
					if case let .returned(value) = try execute(inner, frame, code, returning: returning) {
						return .returned(value)
					}
				}
			case let .block(inner):
				if case let .returned(value) = try execute(inner, frame, code, returning: returning) {
					return .returned(value)
				}
			case let .notRead(what): throw NotRead(what)
			}
		}
		return .next
	}

	/// An app's own initializer may log or count, with functions the reader doesn't know. Such a statement sets nothing, so it's passed over and listed.
	private func readable(_ statement: Statement, _ code: Code, _ work: () throws -> Void) throws {
		guard code.isWritten, !Self.sets(statement) else { return try work() }
		do { try work() } catch let problem as NotRead { passedOver.insert(problem.description) }
	}

	/// Whether the statement may set a property, leave the function or declare something that later ones read.
	private static func sets(_ statement: Statement) -> Bool {
		switch statement {
		case .expression(.assign), .expression(.binary), .expression(.conditional), .expression(.notRead): true
		case let .expression(.call(.member(base, name), _)):
			switch base {
			case .currentSelf: true
			case let .call(.name("super", _), _): name == "init"
			default: name == "init"
			}
		case .expression: false
		case let .branch(_, then, otherwise): (then + (otherwise ?? [])).contains(where: sets)
		case let .block(inner), let .looping(_, inner): inner.contains(where: sets)
		case .bind, .bindTuple, .declare, .returning, .guarding, .choice, .notRead: true
		}
	}

	private func matches(_ pattern: CasePattern, _ value: Value, _ frame: Frame, _ code: Code) throws -> Bool {
		switch pattern {
		case .otherwise: return true
		case let .value(expression): return try equal(evaluate(expression, frame, code, expected: nil), value)
		case let .enumeration(name, slots):
			if name == "none" {
				return value.isNone
			}
			if name == "some", !value.isNone {
				if let slot = slots.first ?? nil {
					frame.slots[slot] = value
				}
				return true
			}
			guard case let .enumeration(_, other, values) = value else { throw NotRead("a case of something that isn't an enum") }
			guard other == name else { return false }
			for (slot, value) in zip(slots, values) {
				if let slot {
					frame.slots[slot] = value
				}
			}
			return true
		}
	}

	private func holds(_ conditions: [Condition], _ frame: Frame, _ code: Code) throws -> Bool {
		for condition in conditions {
			switch condition {
			case let .expression(expression):
				guard case let .boolean(holds) = try evaluate(expression, frame, code, expected: nil) else { throw NotRead("a condition that isn't true or false") }
				if !holds {
					return false
				}
			case let .binding(slot, value):
				let value = try evaluate(value, frame, code, expected: nil)
				if value.isNone {
					return false
				}
				if let slot {
					frame.slots[slot] = value
				}
			}
		}
		return true
	}

	// MARK: Expressions

	func evaluate(_ expression: Expression, _ frame: Frame, _ code: Code, expected: TypeUse?) throws -> Value {
		steps += 1
		if steps > stepLimit {
			throw NotRead("more than \(stepLimit) steps")
		}
		switch expression {
		case let .literal(value): return value
		case let .local(depth, slot, name):
			guard let value = try self.frame(frame, depth).slots[slot] else { throw NotRead("\(name) read before it's set") }
			return value
		case let .localFunctions(functions, _):
			return try .closure(Closure(identifier: next(), body: .reference(functions.map(\.code), self.frame(frame, functions[0].depth), nil), returnType: nil))
		case let .name(name, types): return try named(name, types, frame, code)
		case .currentSelf:
			guard let value = currentSelf(frame) else { throw NotRead("self outside a type") }
			return value
		case let .member(base, name): return try member(base, name, frame, code)
		case let .subscripted(base, key): return try element(evaluate(base, frame, code, expected: nil), evaluate(key, frame, code, expected: nil))
		case .count: throw NotRead("a count for each key that is read")
		case let .implicitMember(name):
			guard let expected else { throw NotRead(".\(name) without a type") }
			return try staticMember(of: expected, name)
		case let .call(callee, arguments): return try call(callee, arguments, frame, code, expected: expected)
		case let .closure(inner):
			let captured = try inner.captures.map { try (slot: $0.slot, value: evaluate($0.value, frame, code, expected: nil)) }
			return try .closure(Closure(identifier: next(), body: .code(inner, frame), returnType: returned(by: expected), captured: captured))
		case let .tuple(elements):
			var types: [TypeUse?] = elements.map { _ in nil }
			if let expected, case let .tuple(parts) = try program.expanded(expected).expression, parts.count == elements.count {
				types = parts.map { expected.with($0.type) }
			}
			return try .tuple(zip(elements, types).map { element, type in try (element.label, evaluate(element.value, frame, code, expected: type)) })
		case let .array(elements): return try .array(elements.map { try evaluate($0, frame, code, expected: nil) })
		case let .dictionary(elements): return try .array(elements.map { try .tuple([("key", evaluate($0.0, frame, code, expected: nil)), ("value", evaluate($0.1, frame, code, expected: nil))]) })
		case let .optionalChaining(base):
			let value = try evaluate(base, frame, code, expected: nil)
			if value.isNone {
				throw Exit.chainIsNone
			}
			return value
		case let .chain(inner):
			do { return try evaluate(inner, frame, code, expected: expected) } catch Exit.chainIsNone { return .none }
		case let .forceUnwrap(base):
			let value = try evaluate(base, frame, code, expected: expected)
			if value.isNone {
				throw Crash("nil unwrapped by force")
			}
			return value
		case let .ternary(condition, then, otherwise):
			return try evaluate(holds([.expression(condition)], frame, code) ? then : otherwise, frame, code, expected: expected)
		case let .binary(name, left, right): return try binary(name, left, right, frame, code, expected)
		case let .not(inner): return try .boolean(!holds([.expression(inner)], frame, code))
		case let .cast(inner, type, isConditional):
			let use = TypeUse(expression: type, context: code.context, bindings: frame.bindings)
			let value = try evaluate(inner, frame, code, expected: use)
			if isConditional, !value.isNone {
				// A generic parameter that nothing has told yet would fit no value, and the code would seem to go another way.
				guard code.genericNames.allSatisfy({ frame.bindings[$0] != nil }), let holds = fits(value, use) else { throw NotRead("as? \(type.text)") }
				return holds ? value : .none
			}
			return value
		case let .metatype(inner):
			// `_ = Home.marker.self` only checks that the type is there.
			guard case let .type(type) = inner, case let .nominal(nominal, types, bindings)? = try program.resolve(type, code.context, frame.bindings) else { return .void }
			return .metatype(nominal, types, bindings: bindings)
		case let .type(type):
			switch try program.resolve(type, code.context, frame.bindings) {
			case let .nominal(nominal, types, bindings)?: return .metatype(nominal, types, bindings: bindings)
			case let .outside(name, types, context)?: return .wrapperType(name: name, types, context)
			case .use?, nil: throw NotRead("type \(type.text) as a value")
			}
		case let .assign(target, value): return try assign(target, value, frame, code)
		case .discard: throw NotRead("_ as a value")
		case let .interpolation(parts):
			return try .string(parts.map { try text(evaluate($0, frame, code, expected: nil)) }.joined())
		case let .conditional(statement):
			guard case let .returned(value) = try execute([statement], frame, code, returning: expected) else { throw NotRead("an if without a value") }
			return value
		case let .attempt(inner): return try evaluate(inner, frame, code, expected: expected)
		case let .notRead(what): throw NotRead(what)
		}
	}

	private func text(_ value: Value) throws -> String {
		switch value {
		case let .string(text): text
		case let .integer(number): "\(number)"
		case let .number(number): "\(number)"
		case let .boolean(value): "\(value)"
		case let .token(token): "<\(token.identifier)>"
		case .none: "nil"
		case .void, .object, .closure, .builder, .lazy, .tuple, .array, .metatype, .wrapperType, .enumeration: throw NotRead("an object printed into a text")
		}
	}

	private func returned(by expected: TypeUse?) throws -> TypeUse? {
		guard let expected else { return nil }
		if case let .function(_, result) = expected.expression.withoutOptional {
			return expected.with(result)
		}
		let whole = try program.expanded(expected)
		if case let .function(_, result) = whole.expression.withoutOptional {
			return whole.with(result)
		}
		if case let .named(path) = whole.expression, path.last?.name == "Builder", let wrapper = path.dropLast().last, Program.wrappers.contains(wrapper.name), let last = wrapper.arguments.last {
			return whole.with(last)
		}
		return nil
	}

	/// A count that the app keeps in a global or static variable stays as it is: no object depends on it, and a loop that counts would never repeat its state.
	private func keepCount(_ value: Value, _ name: String) throws {
		switch value {
		case .integer, .number: break
		default: throw NotRead("\(name) set outside a type")
		}
	}

	private func assign(_ target: Expression, _ value: Expression, _ frame: Frame, _ code: Code) throws -> Value {
		switch target {
		case .discard:
			_ = try evaluate(value, frame, code, expected: nil)
		case let .local(depth, slot, _):
			try self.frame(frame, depth).slots[slot] = evaluate(value, frame, code, expected: nil)
		case let .member(.currentSelf, name), let .name(name, _):
			guard case let .object(object)? = currentSelf(frame) else {
				try keepCount(evaluate(target, frame, code, expected: nil), name)
				return .void
			}
			if !([object.nominal] + ancestors(object.nominal)).contains(where: { $0.stored.contains { $0.name == name } }) {
				try keepCount(evaluate(target, frame, code, expected: nil), name)
				return .void
			}
			if object.nominal.kind == .structure, code.name != "init" {
				throw NotRead("a struct that changes itself")
			}
			let property = ([object.nominal] + ancestors(object.nominal)).lazy.flatMap(\.stored).first { $0.name == name }
			guard property != nil else { throw NotRead("\(name) set, which isn't stored") }
			let type = property.flatMap { property in property.type.map { TypeUse(expression: $0, context: property.context, bindings: frame.bindings) } }
			object.fields[name] = try evaluate(value, frame, code, expected: type)
		case let .member(base, name):
			let owner = try evaluate(base, frame, code, expected: nil)
			if case .metatype = owner {
				try keepCount(member(of: owner, name, from: code.context.module), name)
				return .void
			}
			guard case let .object(object) = owner, object.nominal.kind == .reference else { throw NotRead("a member of a struct set from outside: \(name)") }
			object.fields[name] = try evaluate(value, frame, code, expected: nil)
		case let .count(.name(name, _)):
			// As in `keepCount`: a count outside every object stays as it is.
			if case let .object(object)? = currentSelf(frame), ([object.nominal] + ancestors(object.nominal)).contains(where: { $0.stored.contains { $0.name == name } }) {
				throw NotRead("a count for each key in \(name), which an object holds")
			}
		case let .subscripted(base, key):
			guard case var .array(elements) = try evaluate(base, frame, code, expected: nil) else { throw NotRead("[…] of something else set") }
			let key = try evaluate(key, frame, code, expected: nil), new = try evaluate(value, frame, code, expected: nil)
			guard case .string = key else { throw NotRead("[…] set by a key that isn't a type") }
			elements = try elements.filter {
				element in if case let .tuple(parts) = element, parts.count == 2 {
					try !equal(parts[0].value, key)
				} else {
					true
				}
			}
			if !new.isNone {
				elements.append(.tuple([("key", key), ("value", new)]))
			}
			return try assign(base, .literal(.array(elements)), frame, code)
		default: throw NotRead("an assignment to something else")
		}
		return .void
	}

	private func equal(_ left: Value, _ right: Value) throws -> Bool {
		switch (left, right) {
		case (.none, .none): true
		case (.none, _), (_, .none): false
		case let (.integer(left), .integer(right)): left == right
		case let (.number(left), .number(right)): left == right
		case let (.string(left), .string(right)): left == right
		case let (.boolean(left), .boolean(right)): left == right
		case let (.object(left), .object(right)): left === right
		case let (.token(left), .token(right)): left === right
		default: throw NotRead("two values compared")
		}
	}

	private func binary(_ name: String, _ left: Expression, _ right: Expression, _ frame: Frame, _ code: Code, _ expected: TypeUse?) throws -> Value {
		if name == "??" {
			var expected = expected
			if expected == nil, case let .local(0, slot, _) = left, let type = code.parameters.first(where: { $0.slot == slot })?.type {
				expected = TypeUse(expression: type.withoutOptional, context: code.context, bindings: frame.bindings)
			}
			let value = try evaluate(left, frame, code, expected: expected)
			return try value.isNone ? evaluate(right, frame, code, expected: expected) : value
		}
		if name == "&&" {
			return try .boolean(holds([.expression(left)], frame, code) && holds([.expression(right)], frame, code))
		}
		if name == "||" {
			return try .boolean(holds([.expression(left)], frame, code) || holds([.expression(right)], frame, code))
		}
		let first = try evaluate(left, frame, code, expected: nil), second = try evaluate(right, frame, code, expected: nil)
		switch name {
		case "==", "===": return try .boolean(equal(first, second))
		case "!=", "!==": return try .boolean(!equal(first, second))
		default: break
		}
		if case let .integer(first) = first, case let .integer(second) = second {
			switch name {
			case "+": return .integer(first &+ second)
			case "-": return .integer(first &- second)
			case "*": return .integer(first &* second)
			case "<": return .boolean(first < second)
			case ">": return .boolean(first > second)
			case "<=": return .boolean(first <= second)
			case ">=": return .boolean(first >= second)
			case "/", "%":
				if second == 0 {
					throw Crash("a division by zero")
				}
				return .integer(name == "/" ? first / second : first % second)
			case "&": return .integer(first & second)
			case "|": return .integer(first | second)
			case "^": return .integer(first ^ second)
			case "<<", "&<<": return .integer(first << second)
			case ">>", "&>>": return .integer(first >> second)
			default: break
			}
		}
		if case let .string(first) = first, case let .string(second) = second, name == "+" {
			return .string(first + second)
		}
		throw NotRead("operator \(name)")
	}

	// MARK: Names

	private func functions(_ name: String, _ nominal: Nominal) -> [Code] {
		for ancestor in ancestors(nominal) {
			if let found = ancestor.functions[name] {
				return found
			}
		}
		return []
	}

	private func moduleFunctions(_ name: String, _ context: TypeContext) throws -> [Code] {
		if let found = context.module.functions[name] {
			return found
		}
		return program.modules.filter { context.module.imports.contains($0.name) || context.module.imports.isEmpty }.flatMap { $0.functions[name] ?? [] }
	}

	private func instance(_ object: Object, _ name: String) throws -> Value? {
		if let value = object.fields[name] {
			return value
		}
		for nominal in ancestors(object.nominal) {
			if let property = nominal.stored.first(where: { $0.name == name }) {
				guard property.isLazy, let code = property.initialCode else { throw NotRead("\(nominal.name).\(name) read before it's set") }
				let value = try run(code, Frame(count: code.slotCount, parent: nil, currentSelf: .object(object), identifier: next()), expected: nil)
				object.fields[name] = value
				return value
			}
			if nominal.kind == .proto, let own = object.nominal.computed[name] {
				return try run(own, Frame(count: own.slotCount, parent: nil, currentSelf: .object(object), identifier: next()), expected: nil)
			}
			if let code = nominal.computed[name] {
				return try run(code, Frame(count: code.slotCount, parent: nil, currentSelf: .object(object), identifier: next(), bindings: object.bindings), expected: nil)
			}
			if let found = nominal.functions[name] {
				return .closure(Closure(identifier: next(), body: .reference(found, nil, .object(object)), returnType: nil))
			}
		}
		return nil
	}

	/// Marks what a static or global property holds. What generated code keeps there is made once where each type should get its own.
	private func keep(_ value: Value, madeBy code: Code) {
		if case let .lazy(lazy) = value {
			lazy.isMadeOnce = code.isGenerated
		}
		guard case let .object(object) = value else { return }
		if code.isGenerated {
			object.isMadeOnce = true
		} else {
			object.isKept = true
		}
	}

	private func ofType(_ nominal: Nominal, _ name: String, from module: Module? = nil) throws -> Value? {
		for nominal in ancestors(nominal) {
			if let value = nominal.staticValues[name] {
				return value
			}
			if let property = nominal.staticStored[name] {
				guard let code = property.initialCode else { return Value.none }
				let value = try run(code, Frame(count: code.slotCount, parent: nil, currentSelf: .metatype(nominal, [], bindings: [:]), identifier: next()), expected: nil)
				keep(value, madeBy: code)
				nominal.staticValues[name] = value
				return value
			}
			if let code = nominal.staticComputed[name] {
				return try run(code, Frame(count: code.slotCount, parent: nil, currentSelf: .metatype(nominal, [], bindings: [:]), identifier: next()), expected: nil)
			}
			if let values = nominal.cases[name], values.isEmpty {
				return .enumeration(nominal, name, [])
			}
			if let found = nominal.staticFunctions[name] {
				return .closure(Closure(identifier: next(), body: .reference(found, nil, .metatype(nominal, [], bindings: [:])), returnType: nil))
			}
			if let nested = module.flatMap({ nominal.nested(name, from: $0) }) ?? nominal.nested[name] {
				return .metatype(nested, [], bindings: [:])
			}
			if let alias = nominal.aliases[name], case let .nominal(found, types, bindings)? = try program.resolve(alias.expression, alias.context, alias.bindings) {
				return .metatype(found, types, bindings: bindings)
			}
		}
		return nil
	}

	private func named(_ name: String, _ types: [TypeExpression], _ frame: Frame, _ code: Code) throws -> Value {
		switch currentSelf(frame) {
		case let .object(object)?: if let value = try instance(object, name) {
				return value
			}
		case let .metatype(nominal, _, _)?: if name != "Self", let value = try ofType(nominal, name, from: code.context.module) {
				return value
			}
		default: break
		}
		switch try program.resolve(.named([(name, types)]), code.context, frame.bindings) {
		case let .nominal(nominal, types, bindings)?: return .metatype(nominal, types, bindings: bindings)
		case let .outside(found, types, context)?:
			if Program.wrappers.contains(found) {
				return .wrapperType(name: found, types, context)
			}
		case .use?, nil: break
		}
		let functions = try moduleFunctions(name, code.context)
		if !functions.isEmpty {
			return .closure(Closure(identifier: next(), body: .reference(functions, nil, nil), returnType: nil))
		}
		for module in [code.context.module] + program.modules {
			if let value = module.variableValues[name] {
				return value
			}
			if let property = module.variables[name], let initial = property.initialCode {
				let value = try run(initial, Frame(count: initial.slotCount, parent: nil, currentSelf: nil, identifier: next()), expected: nil)
				keep(value, madeBy: initial)
				module.variableValues[name] = value
				return value
			}
		}
		throw NotRead("nothing named \(name)")
	}

	private func staticMember(of type: TypeUse, _ name: String) throws -> Value {
		if name == "none" {
			return .none
		}
		guard case let .nominal(nominal, _, _)? = try program.resolve(type.expression, type.context, type.bindings), let value = try ofType(nominal, name, from: type.context.module) else { throw NotRead(".\(name) of \(type.expression.text)") }
		return value
	}

	private func member(_ base: Expression, _ name: String, _ frame: Frame, _ code: Code) throws -> Value {
		if case let .name(first, _) = base, let module = program.modules.first(where: { $0.name == first }), code.context.module.types[first] == nil {
			if let type = module.types[name] {
				return .metatype(type, [], bindings: [:])
			}
			if let functions = module.functions[name] {
				return .closure(Closure(identifier: next(), body: .reference(functions, nil, nil), returnType: nil))
			}
			if let alias = module.aliases[name], case let .nominal(found, types, bindings)? = try program.resolve(alias.expression, alias.context) {
				return .metatype(found, types, bindings: bindings)
			}
		}
		if case let .name("SafeDI", _) = base {
			return .wrapperType(name: name, [], code.context)
		}
		return try member(of: evaluate(base, frame, code, expected: nil), name, from: code.context.module)
	}

	private func member(of value: Value, _ name: String, from module: Module? = nil) throws -> Value {
		switch value {
		case let .object(object):
			if let found = try instance(object, name) {
				return found
			}
			throw NotRead("\(object.nominal.name).\(name)")
		case let .lazy(lazy):
			guard name == "instance" else { throw NotRead("\(name) of a lazy value") }
			return try read(lazy)
		case let .builder(builder):
			guard name == "instantiate" else { throw NotRead("\(name) of a builder") }
			return .closure(Closure(identifier: next(), body: .opening(builder), returnType: nil))
		case let .tuple(elements):
			if let index = Int(name), elements.indices.contains(index) {
				return elements[index].value
			}
			if let found = elements.first(where: { $0.label == name }) {
				return found.value
			}
			throw NotRead("\(name) of a tuple")
		case let .token(token):
			if let known = token.members[name] {
				return known
			}
			let made = self.token(token.name + "." + name, madeFrom: token)
			token.members[name] = made
			return made
		case let .metatype(nominal, types, _):
			if name == "init" {
				return .closure(Closure(identifier: next(), body: .initializer(nominal, types), returnType: nil))
			}
			if let found = try ofType(nominal, name, from: module) {
				return found
			}
			throw NotRead("\(nominal.name).\(name)")
		case .none: throw NotRead("\(name) of nil")
		case let .array(elements):
			switch name {
			case "count": return .integer(elements.count)
			case "isEmpty": return .boolean(elements.isEmpty)
			case "first": return elements.first ?? Value.none
			default: throw NotRead("\(name) of an array")
			}
		case .void, .integer, .number, .string, .boolean, .closure, .wrapperType, .enumeration: throw NotRead("\(name) of a plain value")
		}
	}

	private func call(_ callee: Expression, _ arguments: [Argument], _ frame: Frame, _ code: Code, expected: TypeUse?) throws -> Value {
		switch callee {
		case let .localFunctions(functions, name):
			let depths = Dictionary(functions.map { ($0.code.identifier, $0.depth) }, uniquingKeysWith: { first, _ in first })
			guard let (chosen, places) = try choose(functions.map(\.code), arguments, name, from: code.context, frame, code) else { throw NotRead("no function \(name) fits") }
			let parent = try self.frame(frame, depths[chosen.identifier] ?? 0)
			return try invoke(chosen, places, arguments, parent: parent, currentSelf: nil, bindings: parent.bindings, from: frame, code, returning: expected)
		case let .implicitMember(name):
			guard let expected else { throw NotRead(".\(name)(…) without a type") }
			if name == "init" {
				guard let found = try program.resolve(expected.expression, expected.context, expected.bindings) else { throw NotRead(".init of \(expected.expression.text)") }
				return try make(found, arguments, frame, code, expected: expected)
			}
			if name == "some", arguments.count == 1 {
				return try evaluate(arguments[0].value, frame, code, expected: expected)
			}
			guard case let .nominal(nominal, _, _)? = try program.resolve(expected.expression, expected.context, expected.bindings) else { throw NotRead(".\(name)(…) of \(expected.expression.text)") }
			return try call(nominal, [], name, arguments, frame, code, expected)
		case let .member(.currentSelf, "init"):
			guard case let .object(object)? = currentSelf(frame) else { throw NotRead("self.init outside an initializer") }
			return try construct(object, code.context.nominal ?? object.nominal, frame.bindings, arguments, frame, code)
		case .member(.name("super", _), "init"):
			guard case let .object(object)? = currentSelf(frame), let nominal = code.context.nominal else { throw NotRead("super.init outside an initializer") }
			guard let parent = superclass(nominal) else { return .void }
			return try construct(object, parent, [:], arguments, frame, code)
		case let .member(.name("super", _), name):
			guard case let .object(object)? = currentSelf(frame), let parent = code.context.nominal.flatMap(superclass) else { throw NotRead("super outside a class") }
			return try call(functions(name, parent), name, .object(object), arguments, frame, code, expected)
		case let .member(base, name):
			return try call(base, name, arguments, frame, code, expected)
		case let .type(type):
			guard let found = try program.resolve(type, code.context, frame.bindings) else { throw NotRead("type \(type.text)") }
			return try make(found, arguments, frame, code, expected: expected)
		case let .name(name, types):
			// A method or a closure of the type around the code comes before anything of the module.
			switch currentSelf(frame) {
			case let .object(object)?:
				if let field = object.fields[name] {
					return try call(field, values(arguments, frame, code))
				}
				let methods = functions(name, object.nominal)
				if !methods.isEmpty {
					return try call(methods, name, .object(object), arguments, frame, code, expected)
				}
				if let value = try instance(object, name) {
					return try call(value, values(arguments, frame, code))
				}
			case let .metatype(nominal, _, _)?:
				if nominal.staticFunctions[name] != nil {
					return try call(nominal, [], name, arguments, frame, code, expected)
				}
			default: break
			}
			if let nominal = code.context.nominal, nominal.staticFunctions[name] != nil {
				throw NotRead("a static function called on an instance")
			}
			let functions = try moduleFunctions(name, code.context)
			if !functions.isEmpty {
				return try call(functions, name, nil, arguments, frame, code, expected)
			}
			if name == "ObjectIdentifier", arguments.count == 1 {
				return try .string("type " + identified(arguments[0].value, frame, code))
			}
			if name == "type" || name == "ObjectIdentifier" || name == "withExtendedLifetime" {
				throw NotRead("\(name)(…)")
			}
			guard let found = try program.resolve(.named([(name, types)]), code.context, frame.bindings) else { throw NotRead("nothing named \(name)") }
			return try make(found, arguments, frame, code, expected: expected)
		default:
			return try call(evaluate(callee, frame, code, expected: nil), values(arguments, frame, code))
		}
	}

	/// The type whose identifier is taken, written out.
	private func identified(_ expression: Expression, _ frame: Frame, _ code: Code) throws -> String {
		var name: String?
		switch expression {
		case let .metatype(.type(type)): name = spelled(TypeUse(expression: type, context: code.context, bindings: frame.bindings))
		case let .call(.name("type", _), arguments) where arguments.count == 1:
			guard case let .object(object) = try evaluate(arguments[0].value, frame, code, expected: nil) else { break }
			let parts = object.nominal.genericNames.map { object.bindings[$0].flatMap { spelled($0) } }
			if !parts.contains(where: { $0 == nil }) {
				name = object.nominal.qualifiedName + "<" + parts.compactMap(\.self).joined(separator: ", ") + ">"
			}
		default: break
		}
		guard let name else { throw NotRead("ObjectIdentifier(…)") }
		return name
	}

	private func element(_ base: Value, _ key: Value) throws -> Value {
		guard case let .array(elements) = base else { throw NotRead("[…] of something else") }
		for element in elements {
			if case let .tuple(parts) = element, parts.count == 2, parts[0].label == "key", try equal(parts[0].value, key) {
				return parts[1].value
			}
		}
		if case let .integer(index) = key, elements.indices.contains(index) {
			return elements[index]
		}
		if case .integer = key {
			throw NotRead("[…] out of range")
		}
		return .none
	}

	private func values(_ arguments: [Argument], _ frame: Frame, _ code: Code) throws -> [Value] {
		try arguments.map { try evaluate($0.value, frame, code, expected: nil) }
	}

	private func call(_ candidates: [Code], _ name: String, _ currentSelf: Value?, _ arguments: [Argument], _ frame: Frame, _ code: Code, _ expected: TypeUse?) throws -> Value {
		guard let (chosen, places) = try choose(candidates, arguments, name, from: code.context, frame, code) else { throw NotRead("no function \(name) fits") }
		let isOwnMock = chosen.isWritten && name.lowercased().contains("mock")
		guard name == "instantiate" || isOwnMock, chosen.isStatic, chosen.context.nominal?.isInstantiable ?? false else {
			var bindings: [String: TypeUse] = [:]
			if case let .object(object)? = currentSelf {
				bindings = object.bindings
			}
			return try invoke(chosen, places, arguments, parent: nil, currentSelf: currentSelf, bindings: bindings, from: frame, code, returning: expected)
		}
		// Keeps what the function was given, which its result may not show.
		let inside = Frame(count: chosen.slotCount, parent: nil, currentSelf: currentSelf, identifier: next())
		var given: [String: Value] = [:]
		for (parameter, place) in zip(chosen.parameters, places) {
			let type = use(parameter.type, chosen, inside)
			guard let place else {
				guard isOwnMock, let initial = parameter.initial else { throw NotRead("instantiate with a default value") }
				inside.slots[parameter.slot] = try argument(initial, for: type, isAutoclosure: parameter.isAutoclosure, inside, chosen)
				continue
			}
			let value = try argument(arguments[place].value, for: type, isAutoclosure: parameter.isAutoclosure, frame, code)
			inside.slots[parameter.slot] = value
			given[parameter.label ?? parameter.name] = value
		}
		let made = try run(chosen, inside, expected: expected)
		if case let .object(object) = made {
			object.given = given
			object.isFromOwnMock = isOwnMock
		}
		return made
	}

	/// A static function, an enum's case or a nested type's initializer.
	private func call(_ nominal: Nominal, _ types: [TypeUse], _ name: String, _ arguments: [Argument], _ frame: Frame, _ code: Code, _ expected: TypeUse?) throws -> Value {
		if name == "init" {
			return try construct(nominal, frame.bindings, arguments, frame, code)
		}
		for place in ancestors(nominal) {
			if var functions = place.staticFunctions[name] {
				if functions.count > 1, !types.isEmpty {
					// `Box<Int>.instantiate()` beside one for `Box<String>`: the type tells them apart.
					let wanted = "<" + types.map(\.expression.text).joined(separator: ", ") + ">", fitting = functions.filter { $0.returnType?.text.hasSuffix(wanted) ?? false }
					if !fitting.isEmpty {
						functions = fitting
					}
				}
				return try call(functions, name, .metatype(nominal, [], bindings: [:]), arguments, frame, code, expected)
			}
		}
		if nominal.cases[name] != nil {
			return try .enumeration(nominal, name, values(arguments, frame, code))
		}
		if let value = try ofType(nominal, name, from: code.context.module) {
			if case let .metatype(nested, _, bindings) = value {
				return try make(.nominal(nested, [], bindings: bindings), arguments, frame, code, expected: expected)
			}
			return try call(value, values(arguments, frame, code))
		}
		throw NotRead("\(nominal.name).\(name)(…)")
	}

	private func call(_ base: Expression, _ name: String, _ arguments: [Argument], _ frame: Frame, _ code: Code, _ expected: TypeUse?) throws -> Value {
		if case let .name(first, _) = base, let module = program.modules.first(where: { $0.name == first }), code.context.module.types[first] == nil {
			if let type = module.types[name] {
				return try make(.nominal(type, [], bindings: [:]), arguments, frame, code, expected: expected)
			}
			if let functions = module.functions[name] {
				return try call(functions, name, nil, arguments, frame, code, expected)
			}
		}
		if case .name("SafeDI", _) = base {
			return try make(.outside(name, [], code.context), arguments, frame, code, expected: expected)
		}
		let value = try evaluate(base, frame, code, expected: nil)
		switch value {
		case let .metatype(nominal, types, bindings):
			if name == "init" {
				return try make(.nominal(nominal, types, bindings: bindings), arguments, frame, code, expected: expected)
			}
			return try call(nominal, types, name, arguments, frame, code, expected)
		case let .wrapperType(wrapper, types, context):
			if name == "init" {
				return try make(.outside(wrapper, types, context), arguments, frame, code, expected: expected)
			}
			throw NotRead("\(wrapper).\(name)")
		case let .object(object):
			if let field = object.fields[name] {
				let property = ancestors(object.nominal).lazy.flatMap(\.stored).first { $0.name == name }
				var types: [TypeUse?] = arguments.map { _ in nil }
				if let property, case let .function(parameters, _)? = property.type?.withoutOptional, parameters.count == arguments.count {
					types = parameters.map { TypeUse(expression: $0, context: property.context) }
				}
				return try call(field, zip(arguments, types).map { try evaluate($0.value, frame, code, expected: $1) })
			}
			let methods = functions(name, object.nominal)
			if !methods.isEmpty {
				return try call(methods, name, value, arguments, frame, code, expected)
			}
			if name == "map" || name == "flatMap", arguments.count == 1 {
				return try call(evaluate(arguments[0].value, frame, code, expected: expected.map { $0.with(.function([], $0.expression)) }), [value])
			}
			return try call(member(of: value, name), values(arguments, frame, code))
		case let .builder(builder) where name == "instantiate":
			return try call(builder.closure, values(arguments, frame, code))
		case .none where name == "map" || name == "flatMap": return .none
		case let .array(elements) where name == "contains" && arguments.count == 1:
			let asked = try evaluate(arguments[0].value, frame, code, expected: nil)
			for element in elements {
				let isFound: Value = if case .closure = asked {
					try call(asked, [element])
				} else {
					try .boolean(equal(asked, element))
				}
				guard case let .boolean(isFound) = isFound else { throw NotRead("contains that doesn't answer yes or no") }
				if isFound {
					return .boolean(true)
				}
			}
			return .boolean(false)
		case .void, .integer, .number, .string, .boolean, .closure, .builder, .lazy, .tuple, .array, .enumeration, .token, .none:
			if name == "map" || name == "flatMap", arguments.count == 1 {
				if case let .array(elements) = value {
					let closure = try evaluate(arguments[0].value, frame, code, expected: nil)
					return try .array(elements.map { try call(closure, [$0]) })
				}
				// SafeDI's own code only maps optional values. The app's code may map a made-up array.
				let isApps = if case .token = value {
					!code.isGenerated
				} else {
					false
				}
				if !isApps {
					let closure = try evaluate(arguments[0].value, frame, code, expected: expected.map { $0.with(.function([], $0.expression)) })
					return try call(closure, [value])
				}
			}
			return try call(member(of: value, name), values(arguments, frame, code))
		}
	}

	// MARK: Starting

	/// Calls a type's mock as `X.mock()` does, with what the walk makes up for each parameter it can't leave out or wants to pass.
	func mock(_ code: Code, of nominal: Nominal, everyTime: (Parameter, Value) -> (() throws -> Value)?, _ madeUp: (Parameter, Code) throws -> Value?) throws -> Value {
		let frame = Frame(count: code.slotCount, parent: nil, currentSelf: .metatype(nominal, [], bindings: [:]), identifier: next())
		for parameter in code.parameters {
			let type = use(parameter.type, code, frame)
			if let value = try madeUp(parameter, code) {
				if parameter.isAutoclosure {
					frame.slots[parameter.slot] = .closure(Closure(identifier: next(), body: everyTime(parameter, value).map { .inventing(parameter.name, $0) } ?? .madeUp(value), returnType: nil))
				} else {
					frame.slots[parameter.slot] = value
				}
			} else if let initial = parameter.initial {
				frame.slots[parameter.slot] = try argument(initial, for: type, isAutoclosure: parameter.isAutoclosure, frame, code)
			} else {
				throw NotRead("a mock without its \(parameter.name)")
			}
		}
		return try run(code, frame, expected: nil)
	}

	/// Calls one initializer with some of its parameters given and the others left out.
	func make(_ nominal: Nominal, by code: Code, _ given: (Int, Parameter) throws -> Value?) throws -> Value {
		let object = Object(identifier: next(), nominal: nominal)
		let frame = Frame(count: code.slotCount, parent: nil, currentSelf: .object(object), identifier: next())
		for (index, parameter) in code.parameters.enumerated() {
			if let value = try given(index, parameter) {
				frame.slots[parameter.slot] = parameter.isAutoclosure ? .closure(Closure(identifier: next(), body: .madeUp(value), returnType: nil)) : value
			} else if let initial = parameter.initial {
				frame.slots[parameter.slot] = try argument(initial, for: use(parameter.type, code, frame), isAutoclosure: parameter.isAutoclosure, frame, code)
			} else {
				throw NotRead("\(nominal.name) without its \(parameter.name)")
			}
		}
		return try initialize(object, code, frame)
	}

	/// Makes an app's root as `Root()` does, with a made-up value for each parameter it can't leave out.
	func root(_ nominal: Nominal, _ madeUp: (Parameter, Code) throws -> Value) throws -> Value? {
		let generated = nominal.initializers.filter(\.isGenerated)
		let candidates = generated.isEmpty ? nominal.initializers.filter(\.parameters.isEmpty) : generated
		guard let code = candidates.min(by: { $0.parameters.count < $1.parameters.count }) else { return nil }
		let object = Object(identifier: next(), nominal: nominal)
		let frame = Frame(count: code.slotCount, parent: nil, currentSelf: .object(object), identifier: next())
		for parameter in code.parameters {
			if let initial = parameter.initial {
				let type = use(parameter.type, code, frame)
				frame.slots[parameter.slot] = try argument(initial, for: type, isAutoclosure: parameter.isAutoclosure, frame, code)
			} else {
				let value = try madeUp(parameter, code)
				frame.slots[parameter.slot] = parameter.isAutoclosure ? .closure(Closure(identifier: next(), body: .madeUp(value), returnType: nil)) : value
			}
		}
		return try initialize(object, code, frame)
	}
}
