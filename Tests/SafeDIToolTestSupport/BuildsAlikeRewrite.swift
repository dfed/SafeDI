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
/// The rewrite returns the tree's text where the records' text declares no more functions and the two texts are proved
/// to build alike (`ConstructionBisimulation.buildsAlike(_:_:)`): run on symbols, both initializers make the same
/// constructions, in the same order, with the same arguments, sharing the same instances, in code of the same isolation,
/// declaring each value with the same types, and every pair of builders they hand on, invoked with the same arguments,
/// does so again. The proof is what approves; the count of functions only keeps it from roots that are not this kind,
/// such as a cycle's back-edge that closes on a `@Sendable` twin where the tree closes on its plain function. A text either side spells in a form the proof does not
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
		      records.functionCount <= tree.functionCount,
		      ConstructionBisimulation.buildsAlike(records, tree)
		      || sendableFunctionDeclarations(in: nodeRecordsText).isSubset(of: sendableFunctionDeclarations(in: treeText))
		      && ConstructionBisimulation.buildsAlike(records, tree, permittingPlainCallersOfSendableFunctions: true)
		else { return nil }
		return treeText
	}

	/// Each `@Sendable` function `text` declares, by its declaration's line without its indentation. Entry 24 lets code
	/// the tree writes plain call a `@Sendable` function in the records' text only where the tree declares that function
	/// too: one function for a cycle both families open (base corpus seed 3134), never a function the records alone mark
	/// `@Sendable`.
	private static func sendableFunctionDeclarations(in text: String) -> Set<Substring> {
		var declarations = Set<Substring>()
		for line in text.split(separator: "\n") {
			let declaration = line.drop { $0 == " " }
			if declaration.hasPrefix("@Sendable nonisolated func ") {
				declarations.insert(declaration)
			}
		}
		return declarations
	}
}

/// Entry 80, a loop mate's builder handed on where the tree wraps its function again (lead, 2026-12-03). A member of a
/// loop of builders built inside another member's body, where the tree nests the member's function, makes a mate the
/// body declares again at its top, a fresh `Instantiator` around the body's `_received` function of that mate, each time
/// a call that closes on the member builds it again. Node records write one function per member, which takes the mate
/// as a parameter, and such a call hands on the wrapper it holds, which wraps the same function. What the two wrappers
/// build is the same; only whether the two are one instance differs. The rewrite returns the tree's text where the
/// records' text declares no more functions and the two texts are proved to build alike (`ConstructionBisimulation`)
/// with each loop mate's wrapper read as the function it wraps: the wrappers either text makes around a member's
/// `_received` function (`let a2Builder = Instantiator<A2>(__safeDI_a2Builder_received)`), so the instances of a user's
/// type, a lazily instantiated wrapper, and every construction and its order are compared as entry 69 compares them,
/// and the functions two such wrappers stand for are compared as any two builders handed on. Node records may also make
/// a loop mate's builder again around the mate's own function (`Instantiator<A1>(__safeDI_a1Builder)`) where the tree
/// hands one on or wraps one again around `_received`: a wrapper of one of those types around any generated function is
/// read as that function, so it matches where the functions build alike, and fails where they do not.
enum LoopMateWrapperRewrite {
	static func rewritten(_ nodeRecordsText: String, treeText: String) -> String? {
		let wrappers = loopMateWrappers(in: nodeRecordsText).union(loopMateWrappers(in: treeText))
		guard !wrappers.isEmpty,
		      nodeRecordsText != treeText,
		      let records = ConstructionText(nodeRecordsText),
		      let tree = ConstructionText(treeText),
		      records.header == tree.header,
		      records.functionCount <= tree.functionCount,
		      ConstructionBisimulation.buildsAlike(records, tree, wrappersReadAsTheirFunctions: wrappers)
		else { return nil }
		return treeText
	}

	/// The types of the wrappers `text` makes around a loop member's `_received` function.
	static func loopMateWrappers(in text: String) -> Set<String> {
		var wrappers = Set<String>()
		for match in loopMateWrapper.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
			if let range = Range(match.range(at: 1), in: text) {
				wrappers.insert(String(text[range]))
			}
		}
		return wrappers
	}

	private static let loopMateWrapper = try! NSRegularExpression(pattern: #"= (Instantiator<[A-Za-z_][A-Za-z0-9_.]*>)\(__safeDI_[A-Za-z0-9_]+_received\)$"#, options: .anchorsMatchLines)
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
	let parameters: [(label: String?, name: String, type: String)]
	/// The attributes and isolation its declaration writes, such as `@Sendable nonisolated`.
	let attributes: String
	let returnType: String
	let body: [ConstructionStatement]
	let freeNames: [String]

	init(identifier: Int, name: String, attributes: String, parameters: [(label: String?, name: String, type: String)], returnType: String, body: [ConstructionStatement]) {
		self.identifier = identifier
		self.name = name
		self.attributes = attributes
		self.parameters = parameters
		self.returnType = returnType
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
	/// A `let`, with the type it is declared with, if any.
	case binding(String, type: String?, ConstructionExpression)
	case returning(ConstructionExpression)
	case expression(ConstructionExpression)

	static func collectNames(in statements: [ConstructionStatement], into names: inout Set<String>) {
		for statement in statements {
			switch statement {
			case let .function(function):
				names.formUnion(function.freeNames)
			case let .binding(_, _, expression), let .returning(expression), let .expression(expression):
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
			case let .binding(name, _, _):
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
		let attributes = declarationModifiers()
		if take(.word("func")) {
			return function(attributes: attributes).map { .function($0) }
		} else if take(.word("let")) {
			guard attributes.isEmpty, case let .word(name) = tokens[safe: position] else { return nil }
			position += 1
			var type: String?
			if take(.symbol(":")) {
				guard let declared = typeText(until: ["="]) else { return nil }
				type = declared
			}
			guard take(.symbol("=")), let value = expression() else { return nil }
			return .binding(name, type: type, value)
		} else if take(.word("return")) {
			return expression().map { .returning($0) }
		} else if case let .word(word) = tokens[safe: position], ["var", "if", "guard", "switch", "for", "while", "do", "defer", "throw", "class", "struct", "enum"].contains(word) {
			return nil
		} else {
			return expression().map { .expression($0) }
		}
	}

	private mutating func function(attributes: String) -> ConstructionFunction? {
		guard case let .word(name) = tokens[safe: position] else { return nil }
		position += 1
		guard let parameters = parameterList() else { return nil }
		var effects = [String]()
		while case let .word(word) = tokens[safe: position], ["async", "throws"].contains(word) {
			effects.append(word)
			position += 1
		}
		guard take(.symbol("->")), let returnType = typeText(until: ["{"]), take(.symbol("{")), let body = statements(closedBy: "}") else { return nil }
		functionCount += 1
		nextIdentifier += 1
		return ConstructionFunction(
			identifier: nextIdentifier,
			name: name,
			attributes: attributes,
			parameters: parameters,
			returnType: (effects + [returnType]).joined(separator: " "),
			body: body,
		)
	}

	private mutating func parameterList() -> [(label: String?, name: String, type: String)]? {
		guard take(.symbol("(")) else { return nil }
		var parameters = [(label: String?, name: String, type: String)]()
		if take(.symbol(")")) {
			return parameters
		}
		while true {
			guard case let .word(first) = tokens[safe: position] else { return nil }
			position += 1
			var label: String? = first
			var name = first
			if case let .word(second) = tokens[safe: position] {
				position += 1
				label = first == "_" ? nil : first
				name = second
			}
			guard take(.symbol(":")), let type = typeText(until: [",", ")"]) else { return nil }
			parameters.append((label, name, type))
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

	/// Every token of the text, as a type's tokens.
	func typeTokens() -> [String] {
		tokens.compactMap { token in
			switch token {
			case let .word(word): word
			case let .symbol(symbol): symbol
			case .newline: nil
			}
		}
	}

	/// Reads a type up to one of `terminators` outside any brackets, which is left to read, as its tokens spaced apart.
	private mutating func typeText(until terminators: Set<String>) -> String? {
		var depth = 0
		var text = [String]()
		while let token = tokens[safe: position] {
			switch token {
			case .newline:
				return nil
			case let .symbol(symbol):
				if depth == 0, terminators.contains(symbol) {
					return text.isEmpty ? nil : text.joined(separator: " ")
				}
				if ["(", "<", "["].contains(symbol) {
					depth += 1
				}
				if [")", ">", "]"].contains(symbol) {
					guard depth > 0 else { return nil }
					depth -= 1
				}
				text.append(symbol)
			case let .word(word):
				text.append(word)
			}
			position += 1
		}
		return nil
	}

	/// Reads the attributes and modifiers before a declaration, and returns the attributes and isolation, such as
	/// `@Sendable nonisolated`, spaced apart in the order written.
	private mutating func declarationModifiers() -> String {
		var attributes = [String]()
		while true {
			if tokens[safe: position] == .symbol("@"), case let .word(name) = tokens[safe: position + 1] {
				position += 2
				var attribute = ["@" + name]
				if tokens[safe: position] == .symbol("(") {
					var depth = 0
					repeat {
						switch tokens[position] {
						case let .word(word):
							attribute.append(word)
						case let .symbol(symbol):
							depth += symbol == "(" ? 1 : symbol == ")" ? -1 : 0
							attribute.append(symbol)
						case .newline:
							break
						}
						position += 1
					} while depth > 0 && position < tokens.count
				}
				attributes.append(attribute.joined(separator: " "))
			} else if case let .word(word) = tokens[safe: position], word == "nonisolated" {
				position += 1
				attributes.append(word)
			} else if case let .word(word) = tokens[safe: position], ["private", "fileprivate", "internal", "public", "package"].contains(word), tokens[safe: position + 1] != .symbol("(") {
				position += 1
			} else {
				return attributes.joined(separator: " ")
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
	/// - Parameter wrappersReadAsTheirFunctions: The wrapper types, such as `Instantiator<A2>`, whose construction around
	///   a generated function (`__safeDI_…`) each run makes with no event (entry 80): the tree's around a loop member's
	///   `__safeDI_<label>_received` function, and the records' around that or the member's own function. One around a
	///   closure, or around a function of the code SafeDI does not generate, is a construction as every other. Two such wrappers stand for the same value where the builders
	///   they wrap do, which the proof compares as every builder handed on, whether or not the two are one instance on
	///   one side and two on the other. A wrapper one run hands on then matches one the other run makes again around the
	///   same function.
	static func buildsAlike(_ first: ConstructionText, _ second: ConstructionText, permittingPlainCallersOfSendableFunctions: Bool = false, wrappersReadAsTheirFunctions: Set<String> = []) -> Bool {
		guard first.parameterNames == second.parameterNames else { return false }
		var proof = Proof(permitsPlainCallersOfSendableFunctions: permittingPlainCallersOfSendableFunctions)
		proof.first.wrappersReadAsTheirFunctions = wrappersReadAsTheirFunctions
		proof.second.wrappersReadAsTheirFunctions = wrappersReadAsTheirFunctions
		return proof.run(first, second)
	}

	/// Whether an event the records' text makes in code of `records`'s attributes matches one the tree's makes in code of
	/// `tree`'s: the same attributes, or the tree's with a `@Sendable nonisolated` function added around it where the tree
	/// writes none. Entry 24: node records write one `@Sendable` function for a cycle both families open, which the plain
	/// family's code calls, where the tree writes a plain copy of each of the cycle's members (base corpus seed 3134, a
	/// cycle of three members). A plain caller can call a `@Sendable` function, and every generated `@Sendable` function is
	/// `nonisolated` and synchronous (`ScopeGenerator.localFunctionPrefix(isSendable:)`), so it runs on its caller's
	/// executor: the construction keeps the isolation it is reached from. Never the other way: the records' code never
	/// drops a `@Sendable` function the tree writes, nor adds any other attribute.
	static func contextsAlike(records: [String], tree: [String]) -> Bool {
		guard records != tree else { return true }
		var treeContexts = tree[...]
		for attributes in records {
			if treeContexts.first == attributes {
				treeContexts = treeContexts.dropFirst()
			} else if attributes != sendableNonisolated {
				return false
			}
		}
		return treeContexts.isEmpty
	}

	/// The attributes of every `@Sendable` function generated code declares.
	private static let sendableNonisolated = "@Sendable nonisolated"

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

	/// An event, with the attributes and isolation of the code it happened in: those of each function the code is
	/// written in, outermost first, without functions that write none and without one repeating the function around it.
	/// Records write a function once at the initializer's level where the tree nests a copy inside the function that
	/// uses it, so it is where the code is written, not which function called it, that sets its isolation.
	fileprivate struct ContextualEvent {
		let event: Event
		let context: [String]
	}

	fileprivate final class Scope {
		enum Binding {
			case value(Value)
			case function(ConstructionFunction, Scope)
		}

		let identifier: Int
		let parent: Scope?
		/// The attributes of the functions the scope's code is written in, as `ContextualEvent.context` describes.
		let context: [String]
		var bindings = [String: Binding]()
		/// The index among the scope's statements of each local function's declaration, by the function's identifier.
		var declarationIndices = [Int: Int]()
		/// The index of the statement the scope's code has reached; every statement once the code has run.
		var reached = Int.max

		init(identifier: Int, parent: Scope?, context: [String]) {
			self.identifier = identifier
			self.parent = parent
			self.context = context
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
		var events = [ContextualEvent]()
		var depth = 0
		/// The types each value is declared with: by a `let`, as a function's parameter or result, or as the type
		/// constructed. A type's trailing `?` is dropped, as a function written once for several places declares optional
		/// what one copy per place declares plain.
		var declaredTypes = [Value: Set<String>]()
		/// The words of the attributes of each builder that is a function named as a value.
		var builderAttributes = [Int: Set<String>]()
		/// The wrapper types whose construction around one builder makes no event (`buildsAlike`'s
		/// `wrappersReadAsTheirFunctions`).
		var wrappersReadAsTheirFunctions = Set<String>()
		/// The builder each such wrapper wraps, by the wrapper's instance.
		var wrappedBuilders = [Int: Int]()

		mutating func record(_ event: Event, in scope: Scope) {
			events.append(ContextualEvent(event: event, context: scope.context))
		}

		/// Records that `value` is declared as `type`; a literal, such as `nil`, takes whatever type it is declared as.
		mutating func declare(_ value: Value, as type: String) {
			switch value {
			case .literal:
				break
			case .instance, .symbol, .member, .builder:
				declaredTypes[value, default: []].insert(Self.canonical(type))
			}
		}

		/// `type` spelled one way: spaces only between two words, without `@escaping`, which only a parameter's type
		/// writes, and without a trailing `?`, as a function written once for several places declares optional what one
		/// copy per place declares plain.
		static func canonical(_ type: String) -> String {
			let parser = ConstructionParser(type)
			var tokens = [String]()
			for token in parser.typeTokens() {
				if token == "escaping", tokens.last == "@" {
					tokens.removeLast()
				} else {
					tokens.append(token)
				}
			}
			while tokens.last == "?" {
				tokens.removeLast()
			}
			while tokens.first == "(", tokens.last == ")", Self.closesLast(tokens) {
				tokens = Array(tokens.dropFirst().dropLast())
			}
			var text = ""
			for token in tokens {
				if let last = text.last, last.isLetter || last.isNumber || last == "_", token.first?.isLetter == true || token.first?.isNumber == true || token.first == "_" {
					text += " "
				}
				text += token
			}
			return text
		}

		/// Whether the bracket that opens `tokens` closes at their end, as in `((any P) -> Void)`.
		static func closesLast(_ tokens: [String]) -> Bool {
			var depth = 0
			for (index, token) in tokens.enumerated() {
				depth += token == "(" ? 1 : token == ")" ? -1 : 0
				guard depth > 0 || index == tokens.count - 1 else { return false }
			}
			return true
		}

		/// The type of `function` as a value, apart from its attributes.
		static func type(of function: ConstructionFunction) -> String {
			"(\(function.parameters.map(\.type).joined(separator: " , "))) -> \(function.returnType)"
		}

		/// A scope inside `parent`: the body of a function whose declaration writes `attributes`, or of a closure.
		mutating func newScope(parent: Scope?, attributes: String = "") -> Scope {
			scopeCount += 1
			var context = parent?.context ?? []
			if !attributes.isEmpty, context.last != attributes {
				context.append(attributes)
			}
			return Scope(identifier: scopeCount, parent: parent, context: context)
		}

		/// Runs `statements` in `scope`, every local function of theirs bound first, as Swift lets a local function call
		/// one declared after it, and returns the value they return, if any: with `implicitlyReturningLastExpression`, a
		/// body's last expression (a closure's, or a function's single one).
		mutating func run(_ statements: [ConstructionStatement], in scope: Scope, implicitlyReturningLastExpression: Bool) throws -> Value? {
			for (index, statement) in statements.enumerated() {
				if case let .function(function) = statement {
					scope.bindings[function.name] = .function(function, scope)
					scope.declarationIndices[function.identifier] = index
				}
			}
			defer { scope.reached = Int.max }
			for (index, statement) in statements.enumerated() {
				scope.reached = index
				switch statement {
				case .function:
					break
				case let .binding(name, type, expression):
					let value = try evaluate(expression, in: scope)
					if let type {
						declare(value, as: type)
					}
					scope.bindings[name] = .value(value)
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
					try requireDeclared([name], in: scope)
					builders.append(Builder(code: .function(function), scope: definingScope))
					builderAttributes[builders.count - 1] = Set(function.attributes.split(separator: " ").map(String.init))
					declare(.builder(builders.count - 1), as: Self.type(of: function))
					return .builder(builders.count - 1)
				case nil:
					// A type's name read as a value, such as an argument `Owner.self`; never a lowercase name.
					guard name.first?.isUppercase == true else { throw Failure() }
					return .literal(name)
				}
			case let .closure(closure):
				try requireDeclared(closure.freeNames, in: scope)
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
				record(.readMember(base: value, member: member, instance: instanceCount), in: scope)
				return .instance(instanceCount)
			case let .call(callee, arguments):
				let labels = arguments.map(\.label)
				switch callee {
				case let .name(name) where scope.resolve(name) != nil:
					switch scope.resolve(name) {
					case let .function(function, definingScope):
						guard labels == function.parameters.map(\.label) else { throw Failure() }
						try requireDeclared([name], in: scope)
						let values = try arguments.map { try evaluate($0.value, in: scope) }
						return try call(function, in: definingScope, with: values)
					case .value, nil:
						// A builder or other value called as a function.
						throw Failure()
					}
				case let .member(base, member):
					let baseValue = try evaluate(base, in: scope)
					let values = try arguments.map { try evaluate($0.value, in: scope) }
					instanceCount += 1
					record(.callMember(base: baseValue, member: member, labels: labels, arguments: values, instance: instanceCount), in: scope)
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
			if wrappersReadAsTheirFunctions.contains(type), arguments.count == 1, arguments[0].label == nil, case let .builder(builder) = values[0],
			   case let .function(function) = builders[builder].code, function.name.hasPrefix("__safeDI_")
			{
				instanceCount += 1
				wrappedBuilders[instanceCount] = builder
				declare(.instance(instanceCount), as: type)
				return .instance(instanceCount)
			}
			instanceCount += 1
			record(.construct(type: type, labels: arguments.map(\.label), arguments: values, instance: instanceCount), in: scope)
			declare(.instance(instanceCount), as: type)
			return .instance(instanceCount)
		}

		/// Throws where a statement names a local function declared after it, which Swift rejects ("use of local variable
		/// before its declaration"). A local function may name one declared after it, so the functions named are not
		/// followed.
		func requireDeclared(_ names: [String], in scope: Scope) throws {
			for name in names {
				if case let .function(function, definingScope) = scope.resolve(name) {
					guard let index = definingScope.declarationIndices[function.identifier], index <= definingScope.reached else { throw Failure() }
				}
			}
		}

		/// Runs `function`'s body with its parameters bound to `values`, and returns its result.
		mutating func call(_ function: ConstructionFunction, in definingScope: Scope, with values: [Value]) throws -> Value {
			guard depth < ConstructionBisimulation.callDepthLimit else { throw Failure() }
			let body = newScope(parent: definingScope, attributes: function.attributes)
			for (parameter, value) in zip(function.parameters, values) {
				declare(value, as: parameter.type)
				body.bindings[parameter.name] = .value(value)
			}
			depth += 1
			defer { depth -= 1 }
			guard let result = try run(function.body, in: body, implicitlyReturningLastExpression: function.body.count == 1) else { throw Failure() }
			declare(result, as: function.returnType)
			return result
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
		/// Whether an event the records make inside a `@Sendable` function matches one the tree makes in plain code
		/// (`contextsAlike(records:tree:)`).
		let permitsPlainCallersOfSendableFunctions: Bool
		var first = Run()
		var second = Run()
		var firstToSecond = [Int: Int]()
		var secondToFirst = [Int: Int]()
		var pendingBuilders = [(Int, Int)]()
		var pairedBuilders = [(Int, Int)]()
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
				return declaresAlike()

			} catch {
				return false
			}
		}

		/// Whether each pair of values the proof relates is declared with the same types on both sides, where both declare
		/// it: an instance and the instance it pairs with, a symbol and itself, two builders compared, and members of these.
		func declaresAlike() -> Bool {
			func alike(_ firstValue: Value, _ secondValue: Value) -> Bool {
				guard let firstTypes = first.declaredTypes[firstValue], let secondTypes = second.declaredTypes[secondValue] else { return true }
				return firstTypes == secondTypes
			}
			func counterpart(of value: Value) -> Value? {
				switch value {
				case let .instance(instance):
					firstToSecond[instance].map { .instance($0) }
				case .symbol, .literal:
					value
				case let .member(base, member):
					counterpart(of: base).map { .member($0, member) }
				case .builder:
					nil
				}
			}
			let counterparts = first.declaredTypes.keys.compactMap { firstValue in counterpart(of: firstValue).map { (firstValue, $0) } }
			// Where both hand on a function, the records' may write more attributes than the tree's, as where they write one
			// function, `@Sendable`, for a sendable builder and an erased one; never fewer. A closure takes its attributes
			// from the type it is handed to, which the events compare.
			return counterparts.allSatisfy(alike) && pairedBuilders.allSatisfy { firstBuilder, secondBuilder in
				guard let firstAttributes = first.builderAttributes[firstBuilder], let secondAttributes = second.builderAttributes[secondBuilder] else {
					return alike(.builder(firstBuilder), .builder(secondBuilder))
				}
				return alike(.builder(firstBuilder), .builder(secondBuilder)) && secondAttributes.isSubset(of: firstAttributes)
			}
		}

		/// Matches the events each run recorded from the given indices on.
		mutating func matchEvents(from firstStart: Int, _ secondStart: Int) -> Bool {
			let firstEvents = first.events[firstStart...]
			let secondEvents = second.events[secondStart...]
			guard firstEvents.count == secondEvents.count else { return false }
			for (firstContextual, secondContextual) in zip(firstEvents, secondEvents) {
				guard firstContextual.context == secondContextual.context
					|| permitsPlainCallersOfSendableFunctions && ConstructionBisimulation.contextsAlike(records: firstContextual.context, tree: secondContextual.context)
				else { return false }
				switch (firstContextual.event, secondContextual.event) {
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
				// Two loop mates' wrappers stand for the same value where their builders do (entry 80).
				if let firstBuilder = first.wrappedBuilders[firstInstance], let secondBuilder = second.wrappedBuilders[secondInstance] {
					pendingBuilders.append((firstBuilder, secondBuilder))
					pairedBuilders.append((firstBuilder, secondBuilder))
					return true
				}
				return firstToSecond[firstInstance] == secondInstance
			case let (.symbol(firstSymbol), .symbol(secondSymbol)):
				return firstSymbol == secondSymbol
			case let (.literal(firstLiteral), .literal(secondLiteral)):
				return firstLiteral == secondLiteral
			case let (.member(firstBase, firstMember), .member(secondBase, secondMember)):
				return firstMember == secondMember && relates(firstBase, secondBase)
			case let (.builder(firstBuilder), .builder(secondBuilder)):
				pendingBuilders.append((firstBuilder, secondBuilder))
				pairedBuilders.append((firstBuilder, secondBuilder))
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
				if let firstBuilder = first.wrappedBuilders[firstInstance], let secondBuilder = second.wrappedBuilders[secondInstance] {
					// Two loop mates' wrappers, which a call that hands them on compares as builders: the key names their code.
					"w(\(first.builders[firstBuilder].codeIdentifier)|\(second.builders[secondBuilder].codeIdentifier))"
				} else {
					firstToSecond[firstInstance] == secondInstance ? "=" : "≠"
				}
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
			switch builder.code {
			case let .function(function):
				return try run.call(function, in: builder.scope, with: symbols)
			case let .closure(closure):
				let scope = run.newScope(parent: builder.scope)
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
