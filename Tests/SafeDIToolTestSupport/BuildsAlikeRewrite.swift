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

/// Entry 69, the two initializers build the same constructions, instances and order, event by event (lead, 2026-12-01).
/// The rewrite returns the tree's text where the records' text declares fewer functions and the two texts are proved to
/// build alike (`ConstructionBisimulation.buildsAlike(_:_:)`): run on symbols, both initializers make the same
/// constructions, in the same order, with the same arguments, sharing the same instances, and every pair of builders
/// they hand on, invoked with the same arguments, does so again. A text either side spells in a form the proof does not
/// read is never rewritten. The shape that started it: where a cycle builds a variant again beneath a builder of its own,
/// under another place, node records write one function a variant and pass what differs between its places as
/// arguments, where the tree writes a function apart for the root's place and a family of copies per path
/// (`__safeDI_…_`). The rule also holds roots another entry's rewrite leaves apart while they build alike, such as
/// functions of a cycle's members the tree nests otherwise than entry 42 reads, or an erased builder reused (entry 56's
/// kind).
enum BuildsAlikeRewrite {
	static func rewritten(_ nodeRecordsText: String, treeText: String) -> String? {
		guard nodeRecordsText != treeText,
		      let records = ConstructionText(nodeRecordsText),
		      let tree = ConstructionText(treeText),
		      records.header == tree.header,
		      records.functionCount < tree.functionCount,
		      ConstructionBisimulation.buildsAlike(records, tree)
		else { return nil }
		return treeText
	}
}

/// A root's generated extension read as the statements of its one initializer: what the proof of entry 69 runs.
struct ConstructionText {
	/// The text outside the initializer's body: the extension's line, the initializer's declaration and the lines that
	/// close them.
	let header: [String]
	let parameterNames: [String]
	let body: [ConstructionStatement]
	let functionCount: Int

	init?(_ text: String) {
		let lines = text.components(separatedBy: "\n")
		guard lines.count >= 4,
		      lines[0].hasPrefix("extension "), lines[0].hasSuffix(" {"),
		      lines[lines.count - 1] == "}", lines[lines.count - 2] == "    }",
		      lines[1].hasPrefix("    "), !lines[1].hasPrefix("     "), lines[1].hasSuffix(" {"), lines[1].contains("init(")
		else { return nil }
		// One initializer and nothing else: no other line of the extension's indentation.
		for line in lines[2..<(lines.count - 2)] where !line.isEmpty {
			guard line.hasPrefix("        "), !line.trimmingCharacters(in: .whitespaces).hasPrefix("#") else { return nil }
		}
		header = [lines[0], lines[1], lines[lines.count - 2], lines[lines.count - 1]]
		var signature = ConstructionParser(lines[1].trimmingCharacters(in: .whitespaces))
		guard let names = signature.initializerParameterNames() else { return nil }
		parameterNames = names
		var parser = ConstructionParser(lines[2..<(lines.count - 2)].joined(separator: "\n"))
		guard let statements = parser.statements(closedBy: nil) else { return nil }
		body = statements
		functionCount = parser.functionCount
	}
}

/// A function the text declares, each its own object so that the proof tells declarations apart by identity.
final class ConstructionFunction {
	let identifier: Int
	let name: String
	let parameters: [(label: String?, name: String)]
	let body: [ConstructionStatement]
	let freeNames: [String]

	init(identifier: Int, name: String, parameters: [(label: String?, name: String)], body: [ConstructionStatement]) {
		self.identifier = identifier
		self.name = name
		self.parameters = parameters
		self.body = body
		freeNames = ConstructionStatement.freeNames(of: body, binding: Set(parameters.map(\.name)))
	}
}

/// A closure the text writes, such as an instantiator's trailing closure.
final class ConstructionClosure {
	let identifier: Int
	/// The closure's named parameters, or `nil` for one that reads `$0`, `$1`, ….
	let parameterNames: [String]?
	let body: [ConstructionStatement]
	let freeNames: [String]
	let anonymousParameterCount: Int

	init(identifier: Int, parameterNames: [String]?, body: [ConstructionStatement]) {
		self.identifier = identifier
		self.parameterNames = parameterNames
		self.body = body
		var anonymous = Set<String>()
		ConstructionStatement.collectNames(in: body, into: &anonymous)
		anonymousParameterCount = anonymous.compactMap { $0.hasPrefix("$") ? Int($0.dropFirst()) : nil }.map { $0 + 1 }.max() ?? 0
		let bound = Set(parameterNames ?? (0..<anonymousParameterCount).map { "$\($0)" })
		freeNames = ConstructionStatement.freeNames(of: body, binding: bound)
	}

	var arity: Int {
		parameterNames?.count ?? anonymousParameterCount
	}
}

indirect enum ConstructionExpression {
	case name(String)
	case literal(String)
	case member(ConstructionExpression, String)
	case call(ConstructionExpression, [(label: String?, value: ConstructionExpression)])
	/// A type spelled with its generic arguments, such as `Instantiator<Owner>`.
	case typeName(String)
	case closure(ConstructionClosure)
}

enum ConstructionStatement {
	case function(ConstructionFunction)
	case binding(String, ConstructionExpression)
	case returning(ConstructionExpression)
	case expression(ConstructionExpression)

	static func collectNames(in statements: [ConstructionStatement], into names: inout Set<String>) {
		for statement in statements {
			switch statement {
			case let .function(function):
				names.formUnion(function.freeNames)
			case let .binding(_, expression), let .returning(expression), let .expression(expression):
				collectNames(in: expression, into: &names)
			}
		}
	}

	static func collectNames(in expression: ConstructionExpression, into names: inout Set<String>) {
		switch expression {
		case let .name(name):
			names.insert(name)
		case .literal, .typeName:
			break
		case let .member(base, _):
			collectNames(in: base, into: &names)
		case let .call(callee, arguments):
			collectNames(in: callee, into: &names)
			for argument in arguments {
				collectNames(in: argument.value, into: &names)
			}
		case let .closure(closure):
			names.formUnion(closure.freeNames)
		}
	}

	/// The names `statements` read that neither they nor `bound` declare, sorted.
	static func freeNames(of statements: [ConstructionStatement], binding bound: Set<String>) -> [String] {
		var declared = bound
		for statement in statements {
			switch statement {
			case let .function(function):
				declared.insert(function.name)
			case let .binding(name, _):
				declared.insert(name)
			case .returning, .expression:
				break
			}
		}
		var read = Set<String>()
		collectNames(in: statements, into: &read)
		return read.subtracting(declared).sorted()
	}
}

/// Reads the statements of generated builder code: `let` bindings, local functions, `return`, and expressions made of
/// names, calls, members, instantiators' closures and types. Anything else fails the parse.
struct ConstructionParser {
	private enum Token: Equatable {
		case word(String)
		case symbol(String)
		case newline
	}

	private let tokens: [Token]
	private var position = 0
	private(set) var functionCount = 0
	private var nextIdentifier = 0

	init(_ text: String) {
		var tokens = [Token]()
		var characters = Array(text)[...]
		while let character = characters.first {
			if character == "\n" {
				if tokens.last != .newline {
					tokens.append(.newline)
				}
				characters = characters.dropFirst()
			} else if character == " " || character == "\t" {
				characters = characters.dropFirst()
			} else if character == "/", characters.dropFirst().first == "/" {
				characters = characters.drop { $0 != "\n" }
			} else if character == "-", characters.dropFirst().first == ">" {
				tokens.append(.symbol("->"))
				characters = characters.dropFirst(2)
			} else if character.isLetter || character.isNumber || character == "_" || character == "$" {
				let word = characters.prefix { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "$" }
				tokens.append(.word(String(word)))
				characters = characters.dropFirst(word.count)
			} else if character == "`" {
				// An identifier spelled in backticks, such as `default`, read as its name.
				let rest = characters.dropFirst()
				let word = rest.prefix { $0 != "`" && $0 != "\n" }
				guard rest.dropFirst(word.count).first == "`", !word.isEmpty else {
					tokens.append(.symbol("\u{0}"))
					characters = []
					continue
				}
				tokens.append(.word(String(word)))
				characters = rest.dropFirst(word.count + 1)
			} else if character == "\"" {
				let rest = characters.dropFirst()
				guard let end = rest.firstIndex(of: "\""), !rest[..<end].contains("\\") else {
					tokens.append(.symbol("\u{0}"))
					characters = []
					continue
				}
				tokens.append(.word("\"" + String(rest[..<end]) + "\""))
				characters = rest[rest.index(after: end)...]
			} else {
				tokens.append(.symbol(String(character)))
				characters = characters.dropFirst()
			}
		}
		self.tokens = tokens
	}

	/// The names of the parameters of an initializer's declaration, `public convenience init(a: A, b b: B) {`.
	mutating func initializerParameterNames() -> [String]? {
		while position < tokens.count, tokens[position] != .word("init") {
			position += 1
		}
		position += 1
		guard let parameters = parameterList(), take(.symbol("{")), position == tokens.count else { return nil }
		return parameters.map(\.name)
	}

	/// Statements up to the `}` that closes them, which is taken, or to the end of the text where `closedBy` is `nil`.
	mutating func statements(closedBy closer: String?) -> [ConstructionStatement]? {
		var statements = [ConstructionStatement]()
		while true {
			skipNewlines()
			if position == tokens.count {
				return closer == nil ? statements : nil
			}
			if tokens[position] == .symbol("}") {
				guard closer != nil else { return nil }
				position += 1
				return statements
			}
			guard let statement = statement() else { return nil }
			statements.append(statement)
			guard position == tokens.count || tokens[position] == .newline || tokens[position] == .symbol("}") else { return nil }
		}
	}

	private mutating func statement() -> ConstructionStatement? {
		skipDeclarationModifiers()
		if take(.word("func")) {
			return function().map { .function($0) }
		} else if take(.word("let")) {
			guard case let .word(name) = tokens[safe: position] else { return nil }
			position += 1
			if take(.symbol(":")) {
				guard skipType(until: ["="]) else { return nil }
			}
			guard take(.symbol("=")), let value = expression() else { return nil }
			return .binding(name, value)
		} else if take(.word("return")) {
			return expression().map { .returning($0) }
		} else if case let .word(word) = tokens[safe: position], ["var", "if", "guard", "switch", "for", "while", "do", "defer", "throw", "class", "struct", "enum"].contains(word) {
			return nil
		} else {
			return expression().map { .expression($0) }
		}
	}

	private mutating func function() -> ConstructionFunction? {
		guard case let .word(name) = tokens[safe: position] else { return nil }
		position += 1
		guard let parameters = parameterList() else { return nil }
		while case let .word(word) = tokens[safe: position], ["async", "throws"].contains(word) {
			position += 1
		}
		guard take(.symbol("->")), skipType(until: ["{"]), take(.symbol("{")), let body = statements(closedBy: "}") else { return nil }
		functionCount += 1
		nextIdentifier += 1
		return ConstructionFunction(identifier: nextIdentifier, name: name, parameters: parameters, body: body)
	}

	private mutating func parameterList() -> [(label: String?, name: String)]? {
		guard take(.symbol("(")) else { return nil }
		var parameters = [(label: String?, name: String)]()
		if take(.symbol(")")) {
			return parameters
		}
		while true {
			guard case let .word(first) = tokens[safe: position] else { return nil }
			position += 1
			if case let .word(second) = tokens[safe: position] {
				position += 1
				parameters.append((first == "_" ? nil : first, second))
			} else {
				parameters.append((first, first))
			}
			guard take(.symbol(":")), skipType(until: [",", ")"]) else { return nil }
			if take(.symbol(")")) {
				return parameters
			}
			guard take(.symbol(",")) else { return nil }
		}
	}

	private mutating func expression() -> ConstructionExpression? {
		while case let .word(word) = tokens[safe: position], ["try", "await"].contains(word) {
			position += 1
		}
		guard var expression = primary() else { return nil }
		while true {
			if take(.symbol(".")) || (tokens[safe: position] == .symbol("?") && tokens[safe: position + 1] == .symbol(".")) {
				var optional = false
				if tokens[safe: position] == .symbol(".") {
					position += 1
					optional = true
				}
				guard case let .word(member) = tokens[safe: position] else { return nil }
				position += 1
				expression = .member(expression, (optional ? "?" : "") + member)
			} else if tokens[safe: position] == .symbol("(") {
				position += 1
				guard let arguments = argumentList() else { return nil }
				expression = .call(expression, arguments)
			} else if tokens[safe: position] == .symbol("{") {
				position += 1
				guard let closure = closure() else { return nil }
				if case let .call(callee, arguments) = expression {
					expression = .call(callee, arguments + [(nil, .closure(closure))])
				} else {
					expression = .call(expression, [(nil, .closure(closure))])
				}
			} else if tokens[safe: position] == .symbol("!") {
				position += 1
				expression = .member(expression, "!")
			} else {
				return expression
			}
		}
	}

	private mutating func primary() -> ConstructionExpression? {
		guard let token = tokens[safe: position] else { return nil }
		switch token {
		case let .word(word):
			position += 1
			if word.first == "\"" || word.first?.isNumber == true || word == "nil" || word == "true" || word == "false" {
				return .literal(word)
			}
			if tokens[safe: position] == .symbol("<") {
				guard let arguments = genericArguments() else { return nil }
				return .typeName(word + arguments)
			}
			return .name(word)
		case .symbol("("):
			position += 1
			if take(.symbol(")")) {
				return .literal("()")
			}
			guard let inner = expression(), take(.symbol(")")) else { return nil }
			return inner
		case .symbol, .newline:
			return nil
		}
	}

	private mutating func argumentList() -> [(label: String?, value: ConstructionExpression)]? {
		var arguments = [(label: String?, value: ConstructionExpression)]()
		skipNewlines()
		if take(.symbol(")")) {
			return arguments
		}
		while true {
			skipNewlines()
			var label: String?
			if case let .word(word) = tokens[safe: position], tokens[safe: position + 1] == .symbol(":") {
				label = word
				position += 2
			}
			guard let value = expression() else { return nil }
			arguments.append((label, value))
			skipNewlines()
			if take(.symbol(")")) {
				return arguments
			}
			guard take(.symbol(",")) else { return nil }
		}
	}

	private mutating func closure() -> ConstructionClosure? {
		var parameterNames: [String]?
		// `{ a, b in`: the names before `in` on the closure's first line.
		var scan = position
		var names = [String]()
		while case let .word(word) = tokens[safe: scan], word != "in" {
			names.append(word)
			scan += 1
			if tokens[safe: scan] == .symbol(",") {
				scan += 1
			}
		}
		if tokens[safe: scan] == .word("in"), !names.isEmpty {
			parameterNames = names
			position = scan + 1
		}
		guard let body = statements(closedBy: "}") else { return nil }
		nextIdentifier += 1
		return ConstructionClosure(identifier: -nextIdentifier, parameterNames: parameterNames, body: body)
	}

	private mutating func genericArguments() -> String? {
		var text = ""
		var depth = 0
		repeat {
			guard let token = tokens[safe: position] else { return nil }
			position += 1
			switch token {
			case let .word(word):
				text += word
			case let .symbol(symbol):
				if symbol == "<" {
					depth += 1
				}
				if symbol == ">" {
					depth -= 1
				}
				text += symbol == "," ? ", " : symbol
			case .newline:
				return nil
			}
		} while depth > 0
		return text
	}

	/// Skips a type up to one of `terminators` outside any brackets, which is left to read.
	private mutating func skipType(until terminators: Set<String>) -> Bool {
		var depth = 0
		while let token = tokens[safe: position] {
			switch token {
			case .newline:
				return false
			case let .symbol(symbol):
				if depth == 0, terminators.contains(symbol) {
					return true
				}
				if ["(", "<", "["].contains(symbol) {
					depth += 1
				}
				if [")", ">", "]"].contains(symbol) {
					guard depth > 0 else { return false }
					depth -= 1
				}
			case .word:
				break
			}
			position += 1
		}
		return false
	}

	private mutating func skipDeclarationModifiers() {
		while true {
			if tokens[safe: position] == .symbol("@") {
				position += 2
				if tokens[safe: position] == .symbol("(") {
					var depth = 0
					repeat {
						if tokens[safe: position] == .symbol("(") {
							depth += 1
						}
						if tokens[safe: position] == .symbol(")") {
							depth -= 1
						}
						position += 1
					} while depth > 0 && position < tokens.count
				}
			} else if case let .word(word) = tokens[safe: position], ["nonisolated", "private", "fileprivate", "internal", "public", "package"].contains(word), tokens[safe: position + 1] != .symbol("(") || word == "nonisolated" {
				position += 1
			} else {
				return
			}
			skipNewlines()
		}
	}

	private mutating func skipNewlines() {
		while tokens[safe: position] == .newline {
			position += 1
		}
	}

	private mutating func take(_ token: Token) -> Bool {
		guard tokens[safe: position] == token else { return false }
		position += 1
		return true
	}
}

extension Array {
	fileprivate subscript(safe index: Int) -> Element? {
		indices.contains(index) ? self[index] : nil
	}
}

/// The proof of entry 69: both texts' initializers run on symbols, and their constructions compared.
///
/// A run inlines every call of a local function, binding its parameters to the arguments' values, and records an event
/// for each construction (a call of a type), each call of a value's member and each read of a value's member, in the
/// order Swift evaluates them. A value is a construction's instance, a symbol (a parameter of the initializer or of a
/// builder invoked), a literal, a member of a value, or a builder: a function or closure with the scope it captures.
/// Two runs build alike where their events match one by one (the same type, labels and arguments) and their results
/// match; matching events pair their instances, and a pairing must stay one to one, so instances are shared alike. Two
/// builders handed on in matching events are compared by invoking both with the same fresh symbols. A pair of builders
/// is compared once for each pattern of what they capture (which instances, symbols and builders, and how those pair),
/// so the comparison of builders that build each other again ends; it is coinductive, as equal infinite trees are.
enum ConstructionBisimulation {
	static func buildsAlike(_ first: ConstructionText, _ second: ConstructionText) -> Bool {
		guard first.parameterNames == second.parameterNames else { return false }
		var proof = Proof()
		return proof.run(first, second)
	}

	/// The most builder pairs a proof compares, and the deepest it inlines calls, before it gives up and proves nothing.
	static let builderPairLimit = 20_000
	static let callDepthLimit = 400

	indirect fileprivate enum Value: Hashable {
		case instance(Int)
		case symbol(String)
		case literal(String)
		case member(Value, String)
		case builder(Int)
	}

	fileprivate enum Event {
		case construct(type: String, labels: [String?], arguments: [Value], instance: Int)
		case callMember(base: Value, member: String, labels: [String?], arguments: [Value], instance: Int)
		case readMember(base: Value, member: String, instance: Int)
	}

	fileprivate final class Scope {
		enum Binding {
			case value(Value)
			case function(ConstructionFunction, Scope)
		}

		let identifier: Int
		let parent: Scope?
		var bindings = [String: Binding]()

		init(identifier: Int, parent: Scope?) {
			self.identifier = identifier
			self.parent = parent
		}

		func resolve(_ name: String) -> Binding? {
			bindings[name] ?? parent?.resolve(name)
		}
	}

	fileprivate struct Builder {
		enum Code {
			case function(ConstructionFunction)
			case closure(ConstructionClosure)
		}

		let code: Code
		let scope: Scope

		var codeIdentifier: Int {
			switch code {
			case let .function(function): function.identifier
			case let .closure(closure): closure.identifier
			}
		}

		var arity: Int {
			switch code {
			case let .function(function): function.parameters.count
			case let .closure(closure): closure.arity
			}
		}
	}

	private struct Failure: Error {}

	/// One side's run: its instances, builders and scopes.
	fileprivate struct Run {
		var builders = [Builder]()
		var instanceCount = 0
		var scopeCount = 0
		var events = [Event]()
		var depth = 0

		mutating func newScope(parent: Scope?) -> Scope {
			scopeCount += 1
			return Scope(identifier: scopeCount, parent: parent)
		}

		/// Runs `statements` in `scope`, every local function of theirs declared first, as Swift lets a local function
		/// call one declared after it, and returns the value they return, if any: with
		/// `implicitlyReturningLastExpression`, a body's last expression (a closure's, or a function's single one).
		mutating func run(_ statements: [ConstructionStatement], in scope: Scope, implicitlyReturningLastExpression: Bool) throws -> Value? {
			for case let .function(function) in statements {
				scope.bindings[function.name] = .function(function, scope)
			}
			for (index, statement) in statements.enumerated() {
				switch statement {
				case .function:
					break
				case let .binding(name, expression):
					scope.bindings[name] = try .value(evaluate(expression, in: scope))
				case let .returning(expression):
					return try evaluate(expression, in: scope)
				case let .expression(expression):
					let value = try evaluate(expression, in: scope)
					if implicitlyReturningLastExpression, index == statements.count - 1 {
						return value
					}
				}
			}
			return nil
		}

		mutating func evaluate(_ expression: ConstructionExpression, in scope: Scope) throws -> Value {
			switch expression {
			case let .literal(text):
				return .literal(text)
			case let .typeName(type):
				return .literal(type)
			case let .name(name):
				switch scope.resolve(name) {
				case let .value(value):
					return value
				case let .function(function, definingScope):
					builders.append(Builder(code: .function(function), scope: definingScope))
					return .builder(builders.count - 1)
				case nil:
					// A type's name read as a value, such as an argument `Owner.self`; never a lowercase name.
					guard name.first?.isUppercase == true else { throw Failure() }
					return .literal(name)
				}
			case let .closure(closure):
				builders.append(Builder(code: .closure(closure), scope: scope))
				return .builder(builders.count - 1)
			case let .member(base, member):
				let value = try evaluate(base, in: scope)
				if case .symbol = value {
					return .member(value, member)
				}
				if case .member = value {
					return .member(value, member)
				}
				instanceCount += 1
				events.append(.readMember(base: value, member: member, instance: instanceCount))
				return .instance(instanceCount)
			case let .call(callee, arguments):
				let labels = arguments.map(\.label)
				switch callee {
				case let .name(name) where scope.resolve(name) != nil:
					switch scope.resolve(name) {
					case let .function(function, definingScope):
						guard labels == function.parameters.map(\.label), depth < ConstructionBisimulation.callDepthLimit else { throw Failure() }
						let values = try arguments.map { try evaluate($0.value, in: scope) }
						let body = newScope(parent: definingScope)
						for (parameter, value) in zip(function.parameters, values) {
							body.bindings[parameter.name] = .value(value)
						}
						depth += 1
						defer { depth -= 1 }
						guard let result = try run(function.body, in: body, implicitlyReturningLastExpression: function.body.count == 1) else { throw Failure() }
						return result
					case .value, nil:
						// A builder or other value called as a function.
						throw Failure()
					}
				case let .member(base, member):
					let baseValue = try evaluate(base, in: scope)
					let values = try arguments.map { try evaluate($0.value, in: scope) }
					instanceCount += 1
					events.append(.callMember(base: baseValue, member: member, labels: labels, arguments: values, instance: instanceCount))
					return .instance(instanceCount)
				case let .typeName(type):
					return try construct(type, arguments: arguments, in: scope)
				case let .name(name):
					guard name.first?.isUppercase == true else { throw Failure() }
					return try construct(name, arguments: arguments, in: scope)
				case .literal, .call, .closure:
					throw Failure()
				}
			}
		}

		private mutating func construct(_ type: String, arguments: [(label: String?, value: ConstructionExpression)], in scope: Scope) throws -> Value {
			let values = try arguments.map { try evaluate($0.value, in: scope) }
			instanceCount += 1
			events.append(.construct(type: type, labels: arguments.map(\.label), arguments: values, instance: instanceCount))
			return .instance(instanceCount)
		}

		/// What `builder` captures, as the proof keys a pair of builders by: each name its code reads that a scope binds,
		/// with the value bound, and through each local function it reads, what that function reads in turn. A function
		/// is named by its declaration and the scope it was declared in is followed, never named, so the key stays the
		/// same each time a cycle builds the builder again.
		func captures(of builder: Builder) -> [(path: String, capture: Capture)] {
			var captures = [(path: String, capture: Capture)]()
			var visited = Set<[Int]>()
			func visit(_ names: [String], in scope: Scope, path: String) {
				for name in names {
					switch scope.resolve(name) {
					case let .value(value):
						captures.append((path + name, .value(value)))
					case let .function(function, definingScope):
						captures.append((path + name, .function(function.identifier)))
						guard visited.insert([function.identifier, definingScope.identifier]).inserted else { continue }
						visit(function.freeNames, in: definingScope, path: path + name + ".")
					case nil:
						captures.append((path + name, .unbound))
					}
				}
			}
			switch builder.code {
			case let .function(function):
				captures.append(("", .function(function.identifier)))
				visit(function.freeNames, in: builder.scope, path: "")
			case let .closure(closure):
				visit(closure.freeNames, in: builder.scope, path: "")
			}
			return captures
		}
	}

	fileprivate enum Capture {
		case value(Value)
		case function(Int)
		case unbound
	}

	private struct Proof {
		var first = Run()
		var second = Run()
		var firstToSecond = [Int: Int]()
		var secondToFirst = [Int: Int]()
		var pendingBuilders = [(Int, Int)]()
		var comparedKeys = Set<String>()
		var invocations = 0

		mutating func run(_ firstText: ConstructionText, _ secondText: ConstructionText) -> Bool {
			do {
				let firstScope = first.newScope(parent: nil)
				let secondScope = second.newScope(parent: nil)
				// `self.init(…)` calls a member of the instance the initializer makes: one symbol on both sides.
				firstScope.bindings["self"] = .value(.symbol("self"))
				secondScope.bindings["self"] = .value(.symbol("self"))
				for name in firstText.parameterNames {
					firstScope.bindings[name] = .value(.symbol("init." + name))
					secondScope.bindings[name] = .value(.symbol("init." + name))
				}
				let firstResult = try first.run(firstText.body, in: firstScope, implicitlyReturningLastExpression: false)
				let secondResult = try second.run(secondText.body, in: secondScope, implicitlyReturningLastExpression: false)
				guard firstResult == nil, secondResult == nil, matchEvents(from: 0, 0) else { return false }
				while let (firstBuilder, secondBuilder) = pendingBuilders.popLast() {
					guard try compareBuilders(firstBuilder, secondBuilder) else { return false }
				}
				return true
			} catch {
				return false
			}
		}

		/// Matches the events each run recorded from the given indices on.
		mutating func matchEvents(from firstStart: Int, _ secondStart: Int) -> Bool {
			let firstEvents = first.events[firstStart...]
			let secondEvents = second.events[secondStart...]
			guard firstEvents.count == secondEvents.count else { return false }
			for (firstEvent, secondEvent) in zip(firstEvents, secondEvents) {
				switch (firstEvent, secondEvent) {
				case let (.construct(firstType, firstLabels, firstArguments, firstInstance), .construct(secondType, secondLabels, secondArguments, secondInstance)):
					guard firstType == secondType, firstLabels == secondLabels, relates(firstArguments, secondArguments), pair(firstInstance, secondInstance) else { return false }
				case let (.callMember(firstBase, firstMember, firstLabels, firstArguments, firstInstance), .callMember(secondBase, secondMember, secondLabels, secondArguments, secondInstance)):
					guard firstMember == secondMember, firstLabels == secondLabels, relates(firstBase, secondBase), relates(firstArguments, secondArguments), pair(firstInstance, secondInstance) else { return false }
				case let (.readMember(firstBase, firstMember, firstInstance), .readMember(secondBase, secondMember, secondInstance)):
					guard firstMember == secondMember, relates(firstBase, secondBase), pair(firstInstance, secondInstance) else { return false }
				case (.construct, _), (.callMember, _), (.readMember, _):
					return false
				}
			}
			return true
		}

		mutating func pair(_ firstInstance: Int, _ secondInstance: Int) -> Bool {
			guard firstToSecond[firstInstance] == nil, secondToFirst[secondInstance] == nil else { return false }
			firstToSecond[firstInstance] = secondInstance
			secondToFirst[secondInstance] = firstInstance
			return true
		}

		mutating func relates(_ firstValues: [Value], _ secondValues: [Value]) -> Bool {
			firstValues.count == secondValues.count && zip(firstValues, secondValues).allSatisfy { relates($0, $1) }
		}

		/// Whether two values stand for the same value, queuing two builders to compare.
		mutating func relates(_ firstValue: Value, _ secondValue: Value) -> Bool {
			switch (firstValue, secondValue) {
			case let (.instance(firstInstance), .instance(secondInstance)):
				return firstToSecond[firstInstance] == secondInstance
			case let (.symbol(firstSymbol), .symbol(secondSymbol)):
				return firstSymbol == secondSymbol
			case let (.literal(firstLiteral), .literal(secondLiteral)):
				return firstLiteral == secondLiteral
			case let (.member(firstBase, firstMember), .member(secondBase, secondMember)):
				return firstMember == secondMember && relates(firstBase, secondBase)
			case let (.builder(firstBuilder), .builder(secondBuilder)):
				pendingBuilders.append((firstBuilder, secondBuilder))
				return true
			case (.instance, _), (.symbol, _), (.literal, _), (.member, _), (.builder, _):
				return false
			}
		}

		/// Whether two values stand for the same value, without queuing builders: a key's description of how two
		/// captured values pair.
		func pairing(_ firstValue: Value, _ secondValue: Value, depth: Int) -> String {
			switch (firstValue, secondValue) {
			case let (.instance(firstInstance), .instance(secondInstance)):
				firstToSecond[firstInstance] == secondInstance ? "=" : "≠"
			case let (.symbol(firstSymbol), .symbol(secondSymbol)):
				firstSymbol == secondSymbol ? "=" : "≠"
			case let (.literal(firstLiteral), .literal(secondLiteral)):
				firstLiteral == secondLiteral ? "=" : "≠"
			case let (.member(firstBase, firstMember), .member(secondBase, secondMember)):
				firstMember == secondMember ? pairing(firstBase, secondBase, depth: depth) : "≠"
			case let (.builder(firstBuilder), .builder(secondBuilder)):
				"(" + key(firstBuilder, secondBuilder, depth: depth + 1) + ")"
			case (.instance, _), (.symbol, _), (.literal, _), (.member, _), (.builder, _):
				"≠"
			}
		}

		/// A pair of builders' key: their code, what each captures, and how every capture of one pairs with every capture
		/// of the other.
		func key(_ firstBuilder: Int, _ secondBuilder: Int, depth: Int) -> String {
			let firstCaptures = first.captures(of: first.builders[firstBuilder])
			let secondCaptures = second.captures(of: second.builders[secondBuilder])
			var key = "\(first.builders[firstBuilder].codeIdentifier)|\(second.builders[secondBuilder].codeIdentifier)|"
			func shape(_ capture: Capture) -> String {
				switch capture {
				case .value(.builder): "b"
				case .value: "v"
				case let .function(identifier): "f\(identifier)"
				case .unbound: "u"
				}
			}
			key += firstCaptures.map { $0.path + ":" + shape($0.capture) }.joined(separator: ",") + "|"
			key += secondCaptures.map { $0.path + ":" + shape($0.capture) }.joined(separator: ",") + "|"
			guard depth < 8 else { return key + "…" }
			for case let (_, .value(firstValue)) in firstCaptures {
				for case let (_, .value(secondValue)) in secondCaptures {
					key += pairing(firstValue, secondValue, depth: depth)
				}
				key += ";"
			}
			return key
		}

		mutating func compareBuilders(_ firstBuilder: Int, _ secondBuilder: Int) throws -> Bool {
			let builderKey = key(firstBuilder, secondBuilder, depth: 0)
			guard comparedKeys.insert(builderKey).inserted else { return true }
			invocations += 1
			guard invocations <= ConstructionBisimulation.builderPairLimit else { throw Failure() }
			let firstCode = first.builders[firstBuilder]
			let secondCode = second.builders[secondBuilder]
			guard firstCode.arity == secondCode.arity else { return false }
			let symbols = (0..<firstCode.arity).map { Value.symbol("builder\(invocations).\($0)") }
			let firstStart = first.events.count
			let secondStart = second.events.count
			let firstResult = try Self.invoke(firstCode, with: symbols, in: &first)
			let secondResult = try Self.invoke(secondCode, with: symbols, in: &second)
			return matchEvents(from: firstStart, secondStart) && relates(firstResult, secondResult)
		}

		static func invoke(_ builder: Builder, with symbols: [Value], in run: inout Run) throws -> Value {
			let scope = run.newScope(parent: builder.scope)
			switch builder.code {
			case let .function(function):
				for (parameter, symbol) in zip(function.parameters, symbols) {
					scope.bindings[parameter.name] = .value(symbol)
				}
				guard let result = try run.run(function.body, in: scope, implicitlyReturningLastExpression: function.body.count == 1) else { throw Failure() }
				return result
			case let .closure(closure):
				let names = closure.parameterNames ?? (0..<closure.anonymousParameterCount).map { "$\($0)" }
				for (name, symbol) in zip(names, symbols) {
					scope.bindings[name] = .value(symbol)
				}
				guard let result = try run.run(closure.body, in: scope, implicitlyReturningLastExpression: true) else { throw Failure() }
				return result
			}
		}
	}
}
