/// A value of the app that is being followed. An optional is either `none` or the value itself.
enum Value {
	case none
	case void
	case integer(Int)
	case number(Double)
	case string(String)
	case boolean(Bool)
	case object(Object)
	case closure(Closure)
	case builder(Builder)
	case lazy(LazyValue)
	case tuple([(label: String?, value: Value)])
	case array([Value])
	case metatype(Nominal, [TypeUse], bindings: [String: TypeUse])
	/// One of SafeDI's own types, before it's called with a closure.
	case wrapperType(name: String, [TypeExpression], TypeContext)
	case enumeration(Nominal, String, [Value])
	/// A value the walk made up: something forwarded, or of a type the reader doesn't know.
	case token(Token)

	var isNone: Bool {
		if case .none = self {
			true
		} else {
			false
		}
	}
}

final class Object {
	let identifier: Int
	let nominal: Nominal
	var fields: [String: Value] = [:]
	/// What the generic parameters of its type stand for.
	var bindings: [String: TypeUse] = [:]
	/// What a hand-written `static func instantiate` was given to make it.
	var given: [String: Value] = [:]
	/// A mock that the app wrote for its type made it: what it does with what it's given is the app's own choice.
	var isFromOwnMock = false
	/// The object and property that declare it, once the walk has met it there.
	var owner: String?
	/// The app keeps it in a static property, so it may hand it to several places on purpose.
	var isKept = false
	/// Generated code keeps it in a static property, so every app of the program gets the same one.
	var isMadeOnce = false
	/// The entry of `safeDIOverrides` whose closure made it.
	var setBy: String?
	init(identifier: Int, nominal: Nominal) {
		self.identifier = identifier
		self.nominal = nominal
	}
}

final class Token {
	let identifier: Int
	let name: String
	/// What reading the made-up value gives, the same each time.
	var members: [String: Value] = [:]
	/// The made-up value this one was read, called or wrapped from.
	let source: Token?
	init(identifier: Int, name: String, source: Token? = nil) {
		self.identifier = identifier
		self.name = name
		self.source = source
	}
}

/// The variables of one call.
final class Frame {
	var slots: [Value?]
	let parent: Frame?
	var currentSelf: Value?
	let identifier: Int
	var bindings: [String: TypeUse]
	init(count: Int, parent: Frame?, currentSelf: Value?, identifier: Int, bindings: [String: TypeUse] = [:]) {
		slots = Array(repeating: nil, count: count)
		self.parent = parent
		self.currentSelf = currentSelf
		self.identifier = identifier
		self.bindings = bindings
	}
}

final class Closure {
	enum Body {
		case code(Code, Frame?)
		/// An `@autoclosure` argument.
		case expression(Expression, Frame, Code)
		/// A type's initializer or an overloaded function passed on by its name.
		case reference([Code], Frame?, Value?)
		case initializer(Nominal, [TypeUse])
		/// A closure of the walk's own: gives this value.
		case madeUp(Value)
		/// A closure of the walk's own that makes a new value of the named type at every call.
		case inventing(String, () throws -> Value)
		/// What a test sets in `safeDIOverrides` to make a type itself: it's given what the mock hands on.
		case overriding(String, ([Value]) throws -> Value)
		/// What a SafeDI wrapper's `instantiate` is.
		case opening(Builder)
	}

	let identifier: Int
	let body: Body
	/// What the place that takes the closure says it returns. Code inside may leave a type's name out for it.
	let returnType: TypeUse?
	/// The values of a capture list, by slot.
	let captured: [(slot: Int, value: Value)]
	init(identifier: Int, body: Body, returnType: TypeUse?, captured: [(slot: Int, value: Value)] = []) {
		self.identifier = identifier
		self.body = body
		self.returnType = returnType
		self.captured = captured
	}
}

final class Builder {
	let identifier: Int
	let closure: Closure
	init(identifier: Int, closure: Closure) {
		self.identifier = identifier
		self.closure = closure
	}
}

final class LazyValue {
	enum State { case unread, reading, read(Value) }
	let identifier: Int
	let closure: Closure
	var state = State.unread
	/// The object and property that declare it, once the walk has met it there.
	var owner: String?
	/// Generated code keeps it in a static or global property, so that every app of the program reads the same one.
	var isMadeOnce = false
	init(identifier: Int, closure: Closure) {
		self.identifier = identifier
		self.closure = closure
	}
}
