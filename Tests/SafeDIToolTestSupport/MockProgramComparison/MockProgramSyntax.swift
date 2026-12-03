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
import SwiftParser
import SwiftSyntax

// The comparator reads only Foundation, SwiftParser and SwiftSyntax, so that a package under `Scripts/` can compile these
// files into a binary of its own (`MockProgramComparison`).

/// A function a mock's text declares: a local function of `mock()` or of another function, or a home, a static function
/// another type's extension declares for mocks to call. Each is its own object, so that a run tells declarations apart by
/// identity.
final class MockProgramFunction {
	let identifier: Int
	let name: String
	/// `@Sendable`, `nonisolated`, a global actor: the attributes and modifiers that say how the function may be called,
	/// sorted.
	let attributes: [String]
	let parameters: [MockProgramParameter]
	let body: [MockProgramStatement]
	/// The line the declaration starts on, for a verdict to name.
	let line: Int
	/// The type whose extension declares the function, for a home.
	let homeType: String?
	let freeNames: [String]
	/// Where the function runs: `nonisolated`, or the global actor it or the nearest function around it states, else
	/// `mock()`'s.
	let isolation: String
	/// Whether the body has an `await`, or names the type whose mock declares it, whose isolated members a gain of
	/// `nonisolated` could stop it calling.
	let touchesRootIsolation: Bool
	/// Whether the function is used as a value (stored, or handed to an instantiator or a builder parameter), or called
	/// inside a closure, which the generated code always hands on: where its isolation is kept beyond the call.
	var escapes = false
	/// Whether every use that lets the function escape is inside a non-`Sendable` `Instantiator<T>` it is handed to, which
	/// keeps it on the isolation it is made in: where a function that states no `@Sendable` or `nonisolated` stays
	/// callable as it was.
	var escapesOnlyIntoInstantiators = false
	/// Whether the function's name is only ever called, inside closures or not, and never used as a value.
	var isOnlyCalled = true
	/// Whether the root's file declares the function, rather than a home's file: what a report of the root's functions a
	/// run called names by line.
	let isInRootFile: Bool

	init(identifier: Int, name: String, attributes: [String], parameters: [MockProgramParameter], body: [MockProgramStatement], line: Int, homeType: String?, isolation: String, touchesRootIsolation: Bool, isInRootFile: Bool) {
		self.isInRootFile = isInRootFile
		self.isolation = isolation
		self.touchesRootIsolation = touchesRootIsolation
		self.identifier = identifier
		self.name = name
		self.attributes = attributes
		self.parameters = parameters
		self.body = body
		self.line = line
		self.homeType = homeType
		freeNames = MockProgramStatement.freeNames(of: body, binding: Set(parameters.map(\.name)))
	}
}

struct MockProgramParameter {
	/// The argument label, `nil` for `_`.
	let label: String?
	let name: String
	/// The declared type, spelled without spaces around its punctuation.
	let type: String?
}

/// A closure a mock's text writes, such as an instantiator's trailing closure.
final class MockProgramClosure {
	let identifier: Int
	let attributes: [String]
	/// The closure's named parameters, or `nil` for one that reads `$0`, `$1`, ….
	let parameterNames: [String]?
	let body: [MockProgramStatement]
	let line: Int
	let freeNames: [String]
	let anonymousParameterCount: Int

	init(identifier: Int, attributes: [String], parameterNames: [String]?, body: [MockProgramStatement], line: Int) {
		self.identifier = identifier
		self.attributes = attributes
		self.parameterNames = parameterNames
		self.body = body
		self.line = line
		var read = Set<String>()
		MockProgramStatement.collectNames(in: body, into: &read)
		anonymousParameterCount = read.compactMap { $0.hasPrefix("$") ? Int($0.dropFirst()) : nil }.map { $0 + 1 }.max() ?? 0
		let bound = Set(parameterNames ?? (0..<anonymousParameterCount).map { "$\($0)" })
		freeNames = MockProgramStatement.freeNames(of: body, binding: bound)
	}

	var arity: Int {
		parameterNames?.count ?? anonymousParameterCount
	}
}

struct MockProgramArgument {
	let label: String?
	let value: MockProgramExpression
}

indirect enum MockProgramExpression {
	case name(String, line: Int)
	case literal(String)
	case nilLiteral
	case member(MockProgramExpression, String, line: Int)
	/// `base?.member`: `nil` where the base is.
	case optionalMember(MockProgramExpression, String, line: Int)
	/// `.init(…)` and other members of a type the context names.
	case implicitMember(String)
	case call(MockProgramExpression, [MockProgramArgument], line: Int)
	/// A type spelled with its generic arguments, such as `Instantiator<Owner>`.
	case typeName(String)
	case closure(MockProgramClosure)
	/// `if let name = value { … } else { … }`, as a statement or as the value of a body.
	case ifLet(name: String, value: MockProgramExpression, then: [MockProgramStatement], else: [MockProgramStatement], line: Int)
	/// `condition ? then : else`, whose condition the run knows: `__safeDI_entered.isLeftOut`.
	case conditional(MockProgramExpression, then: MockProgramExpression, else: MockProgramExpression, line: Int)
	/// `(label: value, …)`: a tuple of two or more elements, such as a parameter's default a home spells.
	case tuple([MockProgramArgument])
}

enum MockProgramStatement {
	case function(MockProgramFunction)
	case binding(name: String, type: String?, value: MockProgramExpression, line: Int)
	case returning(MockProgramExpression)
	case expression(MockProgramExpression)
	/// The declarations of the places a mock's cycles enter (`MockEnteredSlot.mockEnteredPlacesDeclaration`), read as the
	/// comparator's own model of them (`MockProgramEntered`), never run.
	case enteredPlaces(MockProgramEnteredForm)

	static func collectNames(in statements: [MockProgramStatement], into names: inout Set<String>) {
		for statement in statements {
			switch statement {
			case let .function(function):
				names.formUnion(function.freeNames)
			case let .binding(_, _, expression, _), let .returning(expression), let .expression(expression):
				collectNames(in: expression, into: &names)
			case .enteredPlaces:
				break
			}
		}
	}

	static func collectNames(in expression: MockProgramExpression, into names: inout Set<String>) {
		switch expression {
		case let .name(name, _):
			names.insert(name)
		case .literal, .nilLiteral, .typeName, .implicitMember:
			break
		case let .member(base, _, _), let .optionalMember(base, _, _):
			collectNames(in: base, into: &names)
		case let .call(callee, arguments, _):
			collectNames(in: callee, into: &names)
			for argument in arguments {
				collectNames(in: argument.value, into: &names)
			}
		case let .tuple(elements):
			for element in elements {
				collectNames(in: element.value, into: &names)
			}
		case let .closure(closure):
			names.formUnion(closure.freeNames)
		case let .ifLet(name, value, then, otherwise, _):
			collectNames(in: value, into: &names)
			names.formUnion(freeNames(of: then, binding: [name]))
			collectNames(in: otherwise, into: &names)
		case let .conditional(condition, then, otherwise, _):
			collectNames(in: condition, into: &names)
			collectNames(in: then, into: &names)
			collectNames(in: otherwise, into: &names)
		}
	}

	/// The names `statements` read that neither they nor `bound` declare, sorted.
	static func freeNames(of statements: [MockProgramStatement], binding bound: Set<String>) -> [String] {
		var declared = bound
		for statement in statements {
			switch statement {
			case let .function(function):
				declared.insert(function.name)
			case let .binding(name, _, _, _):
				declared.insert(name)
			case let .enteredPlaces(form):
				declared.formUnion(form.declaredNames)
			case .returning, .expression:
				break
			}
		}
		var read = Set<String>()
		collectNames(in: statements, into: &read)
		return read.subtracting(declared).sorted()
	}
}

/// The names one form of the entered places declares (`MockEnteredPlacesDeclarationForm`).
struct MockProgramEnteredForm: Hashable {
	let configuredTypeName: String
	let placeTypeName: String
	let enteredTypeName: String
	let noneEnteredName: String

	var declaredNames: Set<String> {
		[configuredTypeName, placeTypeName, enteredTypeName, noneEnteredName, Self.madeTypeName]
	}

	/// The class the plain form holds each configuration in, made the first time it is read; the `Sendable` forms
	/// declare none, so the name is the plain form's alone.
	static let madeTypeName = "__safeDI_Made"

	static let plain = MockProgramEnteredForm(configuredTypeName: "__safeDI_Configured", placeTypeName: "__safeDI_Place", enteredTypeName: "__safeDI_Entered", noneEnteredName: "__safeDI_entered")
	static let sendableBesidePlain = MockProgramEnteredForm(configuredTypeName: "__safeDI_SendableConfigured", placeTypeName: "__safeDI_SendablePlace", enteredTypeName: "__safeDI_SendableEntered", noneEnteredName: "__safeDI_enteredSendable")
}

/// Why a text is not one the comparator reads: a harness fault, never a difference.
struct MockProgramFault: Error, CustomStringConvertible {
	let stage: String
	let line: Int?
	let reason: String
	/// The text itself is wrong where the generator writes it right: a name bound nowhere, a call that does not fit, the
	/// entered places in a form the generator never writes. Where only one side's text is, the two differ; any other fault
	/// is the comparator's own gap.
	var isTextDefect = false

	var description: String {
		"\(stage)\(line.map { " at line \($0)" } ?? ""): \(reason)"
	}
}

/// One side's text, read: the `mock()` it compares and the homes it can call, keyed `Type.name`.
/// What calling a field of a builder of a public mock's places gives: the value it builds, or the builder of the places
/// beneath, by the whole name of the type that nests that builder.
enum MockProgramScopeBuilderField: Equatable {
	case built
	case nested(String)

	static let builderTypeName = "__safeDI_Builder"
	/// The label of the initializer through which `mock()` hands a builder that takes nothing, which every field of the
	/// builder made with it calls, ignoring what the field is handed.
	static let noScopeLabel = "__safeDI_noScope"
	/// The field of the configuration that models a builder made with `noScopeLabel`, which names its type.
	static let scopeField = "__safeDI_scope"
}

struct MockProgramText {
	/// Every declaration of the root's extension other than `mock()`, and `mock()`'s own declaration, as written: these
	/// are compared as text.
	let declarationTexts: [String]
	/// What callers of the root's mock read of `declarationTexts` (`surfaceText(of:)`): each `mock()`'s declaration, and
	/// every other declaration with its private members and every body left out. A public mock root is compared on these
	/// alone (`MockProgramComparison.DeclarationComparison.callersView`), since its other text may change freely.
	let surfaceTexts: [String]
	let mockParameters: [MockProgramParameter]
	/// How many `mock()` declarations the root's text holds.
	let mockCount: Int
	let mockBody: [MockProgramStatement]
	let homes: [String: MockProgramFunction]
	let functionCount: Int
	/// The type of each field of the root's `SafeDIOverrides`, as its initializer declares it.
	let overridesFieldTypes: [String: String]
	/// The default each configuration these texts declare (`SafeDIMockConfiguration`, `SafeDIOverrides`) gives a field,
	/// by field name: its text, and the expression read from it. A field that has no default is left out.
	let fieldDefaults: [String: [(text: String, expression: MockProgramExpression)]]
	/// Where `mock()` runs: the global actor its attributes state, else `nonisolated`.
	let mockIsolation: String
	/// The fields of each builder of a public mock's places (`SafeDIMockScope_<Hole>…__safeDI_Builder`) these texts
	/// declare, by the whole name of the type that nests it (`Panel.SafeDIMockScope_Service.Row_Scope`).
	let scopeBuilderFields: [String: [String: MockProgramScopeBuilderField]]

	/// A debug build of SwiftParser stops at 20 levels of nesting, and a mock's builders nest one level per node of a
	/// chain; the comparison runs on a stack with room for the nesting a corpus graph reaches.
	static let maximumNestingLevel = 4_096

	/// The prefix of a line `UnreadTypeComment` writes for `GenerateCommand` to resolve as it writes each file: a dump's
	/// texts hold it unresolved, and it is read as a comment on both sides.
	static let unreadTypesMarker = "\u{1}UnreadTypes\u{1}"

	/// `production`, the root's generated production file, with its initializer spelled as the `mock()` of the root that
	/// `records` mocks: the signature becomes `static func mock() -> Root` and the closing `self.init(` becomes
	/// `return Root(`, on the lines they held, so that a verdict's line numbers are production's.
	static func productionInitializerAsMock(_ production: String, rootTypeOf records: String) throws -> String {
		guard let rootType = extensions(in: parsed(records)).first(where: { extensionDeclaration in
			extensionDeclaration.memberBlock.members.contains { $0.decl.as(FunctionDeclSyntax.self)?.name.text == "mock" }
		})?.extendedType.trimmedDescription else {
			throw MockProgramFault(stage: "parse", line: nil, reason: "the records declare no mock()")
		}
		let file = parsed(production)
		guard !file.hasError else { throw MockProgramFault(stage: "parse", line: nil, reason: "the production text does not parse") }
		let initializers = extensions(in: file).filter { $0.extendedType.trimmedDescription == rootType }.flatMap { extensionDeclaration in
			extensionDeclaration.memberBlock.members.compactMap { $0.decl.as(InitializerDeclSyntax.self) }
		}
		guard initializers.count == 1, let initializer = initializers.first, let body = initializer.body else {
			throw MockProgramFault(stage: "parse", line: nil, reason: "the production text declares \(initializers.count) initializers of \(rootType)")
		}
		guard initializer.signature.parameterClause.parameters.isEmpty else {
			throw MockProgramFault(stage: "parse", line: nil, reason: "the production initializer of \(rootType) takes arguments")
		}
		guard let last = body.statements.last?.item.as(FunctionCallExprSyntax.self),
		      let callee = last.calledExpression.as(MemberAccessExprSyntax.self),
		      callee.base?.trimmedDescription == "self", callee.declName.baseName.text == "init"
		else {
			throw MockProgramFault(stage: "parse", line: nil, reason: "the production initializer of \(rootType) does not end in self.init(…)")
		}
		let utf8 = Array(production.utf8)
		func text(_ start: AbsolutePosition, _ end: AbsolutePosition) -> String {
			String(decoding: utf8[start.utf8Offset..<end.utf8Offset], as: UTF8.self)
		}
		let signatureStart = initializer.modifiers.first?.positionAfterSkippingLeadingTrivia ?? initializer.initKeyword.positionAfterSkippingLeadingTrivia
		return text(AbsolutePosition(utf8Offset: 0), signatureStart)
			+ "static func mock() -> \(rootType) "
			+ text(body.leftBrace.positionAfterSkippingLeadingTrivia, callee.positionAfterSkippingLeadingTrivia)
			+ "return \(rootType)"
			+ text(callee.endPositionBeforeTrailingTrivia, AbsolutePosition(utf8Offset: utf8.count))
	}

	/// The name a production file's initializer takes as a home (`productionAsHomes`).
	static let productionInitializerName = "__safeDI_initializer"

	/// A user-callable initializer a production file declares: one whose labels name no `__safeDI_` parameter.
	struct ProductionRoot: Hashable {
		let type: String
		/// Each parameter's label (`_` for none), name and type, as the declaration spells them.
		let parameters: [(label: String, name: String, type: String)]

		var key: String {
			type + ".init(" + parameters.map { $0.label + ":" }.joined() + ")"
		}

		static func == (lhs: Self, rhs: Self) -> Bool {
			lhs.key == rhs.key && lhs.parameters.map(\.type) == rhs.parameters.map(\.type)
		}

		func hash(into hasher: inout Hasher) {
			hasher.combine(key)
		}

		/// A root file whose `mock()` takes this initializer's arguments and calls it.
		var callingText: String {
			let declared = parameters.map { "\($0.label) \($0.name): \($0.type)" }.joined(separator: ", ")
			let passed = parameters.map { $0.label == "_" ? $0.name : "\($0.label): \($0.name)" }.joined(separator: ", ")
			return "extension \(type) {\n    static func mock(\(declared)) -> \(type) {\n        \(type)(\(passed))\n    }\n}\n"
		}
	}

	/// `production`, a generated production file, with each initializer of an extension spelled as a static home
	/// `__safeDI_initializer(…) -> Type` that returns what its closing `self.init(…)` or `self = …` makes, on the lines it
	/// held: a construction of the type with the initializer's labels runs it inlined. Also the user-callable initializers.
	static func productionAsHomes(_ production: String) throws -> (text: String, roots: [ProductionRoot]) {
		let file = parsed(production)
		guard !file.hasError else { throw MockProgramFault(stage: "parse", line: nil, reason: "a production text does not parse") }
		var edits = [(start: Int, end: Int, text: String)]()
		var roots = [ProductionRoot]()
		for extensionDeclaration in extensions(in: file) {
			let type = extensionDeclaration.extendedType.trimmedDescription
			for case let initializer? in extensionDeclaration.memberBlock.members.map({ $0.decl.as(InitializerDeclSyntax.self) }) {
				guard let body = initializer.body, initializer.optionalMark == nil, initializer.genericParameterClause == nil, initializer.signature.effectSpecifiers == nil else {
					throw MockProgramFault(stage: "parse", line: nil, reason: "an initializer of \(type) that is failable, generic, effectful or has no body")
				}
				let parameters = initializer.signature.parameterClause.parameters.map { parameter in
					(label: parameter.firstName.text, name: (parameter.secondName ?? parameter.firstName).text, type: parameter.type.trimmedDescription)
				}
				if !parameters.contains(where: { $0.label.hasPrefix("__safeDI_") }) {
					roots.append(ProductionRoot(type: type, parameters: parameters))
				}
				let signatureStart = initializer.modifiers.first?.positionAfterSkippingLeadingTrivia ?? initializer.initKeyword.positionAfterSkippingLeadingTrivia
				edits.append((signatureStart.utf8Offset, initializer.signature.parameterClause.positionAfterSkippingLeadingTrivia.utf8Offset, "static func \(productionInitializerName)"))
				let clauseEnd = initializer.signature.parameterClause.endPositionBeforeTrailingTrivia.utf8Offset
				edits.append((clauseEnd, clauseEnd, " -> \(type)"))
				guard let last = body.statements.last?.item else {
					throw MockProgramFault(stage: "parse", line: nil, reason: "an initializer of \(type) with an empty body")
				}
				if let call = last.as(FunctionCallExprSyntax.self), let callee = call.calledExpression.as(MemberAccessExprSyntax.self), callee.base?.trimmedDescription == "self", callee.declName.baseName.text == "init" {
					edits.append((callee.positionAfterSkippingLeadingTrivia.utf8Offset, callee.endPositionBeforeTrailingTrivia.utf8Offset, "return \(type)"))
				} else if let sequence = last.as(SequenceExprSyntax.self), sequence.elements.count == 3, sequence.elements.first?.trimmedDescription == "self", sequence.elements.dropFirst().first?.is(AssignmentExprSyntax.self) == true, let value = sequence.elements.last {
					edits.append((sequence.positionAfterSkippingLeadingTrivia.utf8Offset, value.positionAfterSkippingLeadingTrivia.utf8Offset, "return "))
				} else {
					throw MockProgramFault(stage: "parse", line: nil, reason: "an initializer of \(type) that ends in neither self.init(…) nor self = …")
				}
			}
		}
		var utf8 = Array(production.utf8)
		for edit in edits.sorted(by: { $0.start > $1.start }) {
			utf8.replaceSubrange(edit.start..<edit.end, with: Array(edit.text.utf8))
		}
		return (String(decoding: utf8, as: UTF8.self), roots)
	}

	static func parsed(_ text: String) -> SourceFileSyntax {
		// Each marker line is emptied rather than removed, so that every line a verdict names keeps its number.
		let text = text.split(separator: "\n", omittingEmptySubsequences: false)
			.map { $0.drop(while: { $0 == " " || $0 == "\t" }).hasPrefix(unreadTypesMarker) ? "" : $0 }
			.joined(separator: "\n")
		var parser = Parser(text, maximumNestingLevel: maximumNestingLevel)
		return SourceFileSyntax.parse(from: &parser)
	}

	/// Reads `rootText`, the root's mock file, and `homeTexts`, the files that declare the homes it calls.
	/// - Parameter acceptsEnteredPlaces: Whether lines are the declaration of the entered places a mock's cycles use,
	///   exactly as the generator writes it for some arguments.
	/// - Parameter mockIndex: Which of the root's `mock()` declarations, in declaration order, is read: a public mock
	///   declares one per access tier.
	init(rootText: String, homeTexts: [String], acceptsEnteredPlaces: @escaping ([String]) -> MockProgramEnteredForm?, mockIndex: Int = 0) throws {
		var reader = MockProgramSyntaxReader(acceptsEnteredPlaces: acceptsEnteredPlaces)
		let root = Self.parsed(rootText)
		guard !root.hasError else { throw MockProgramFault(stage: "parse", line: nil, reason: "the root’s text does not parse") }
		let mockDeclarations = Self.extensions(in: root).flatMap { extensionDeclaration in
			extensionDeclaration.memberBlock.members.compactMap { $0.decl.as(FunctionDeclSyntax.self) }.filter { $0.name.text == "mock" }.map { (extensionDeclaration.extendedType.trimmedDescription, $0) }
		}
		if mockIndex < mockDeclarations.count {
			reader.rootTypeName = mockDeclarations[mockIndex].0
			reader.mockIsolation = MockProgramSyntaxReader.globalActor(in: mockDeclarations[mockIndex].1.attributes.map(\.trimmedDescription)) ?? "nonisolated"
		}
		reader.converter = SourceLocationConverter(fileName: "root", tree: root)
		reader.isReadingRootFile = true
		var declarationTexts = [String]()
		var surfaceTexts = [String]()
		var overridesFieldTypes = [String: String]()
		var mocks = [FunctionDeclSyntax]()
		var homes = [String: MockProgramFunction]()
		var homeDeclarationTexts = [String: String]()
		// A home is found by its name and, where a type declares several of one name (a public mock's tiers), by the labels
		// of the call too. A home the files declare twice is read once, and only where both declarations are the same text:
		// otherwise which one a call reads would decide the verdict.
		func addHome(_ declaration: FunctionDeclSyntax, of type: String) throws {
			let home = try reader.function(declaration, homeType: type)
			let labeledKey = type + "." + home.name + "(" + home.parameters.map { ($0.label ?? "_") + ":" }.joined() + ")"
			let text = declaration.trimmedDescription
			if let earlier = homeDeclarationTexts[labeledKey] {
				guard earlier == text else { throw MockProgramFault(stage: "parse", line: nil, reason: "two declarations of \(labeledKey) differ") }
				return
			}
			homeDeclarationTexts[labeledKey] = text
			homes[type + "." + home.name] = home
			homes[labeledKey] = home
		}
		for extensionDeclaration in Self.extensions(in: root) {
			let extendedType = extensionDeclaration.extendedType.trimmedDescription
			for member in extensionDeclaration.memberBlock.members {
				if let function = member.decl.as(FunctionDeclSyntax.self), function.name.unescapedText == "mock" || function.name.unescapedText.hasPrefix("__safeDI_") {
					if function.name.unescapedText == "mock" {
						mocks.append(function)
						declarationTexts.append(Self.signatureText(of: function))
						surfaceTexts.append(Self.signatureText(of: function))
					} else {
						try addHome(function, of: extendedType)
						// Another module calls a public mock's `__safeDI_mock` twins and construction functions by their
						// signatures, which its callers' view keeps; their bodies are run as homes.
						surfaceTexts += Self.surfaceText(of: DeclSyntax(function)).map { [$0] } ?? []
					}
				} else {
					declarationTexts.append(member.decl.trimmedDescription)
					surfaceTexts += Self.surfaceText(of: member.decl).map { [$0] } ?? []
					if let structure = member.decl.as(StructDeclSyntax.self), structure.name.text == "SafeDIOverrides" {
						for case let initializer? in structure.memberBlock.members.map({ $0.decl.as(InitializerDeclSyntax.self) }) {
							for parameter in initializer.signature.parameterClause.parameters {
								overridesFieldTypes[(parameter.secondName ?? parameter.firstName).unescapedText] = MockProgramSyntaxReader.spelled(parameter.type)
							}
						}
					}
				}
			}
		}
		var homeFiles = [SourceFileSyntax]()
		for homeText in homeTexts {
			let file = Self.parsed(homeText)
			homeFiles.append(file)
			guard !file.hasError else { throw MockProgramFault(stage: "parse", line: nil, reason: "a home’s text does not parse") }
			reader.converter = SourceLocationConverter(fileName: "home", tree: file)
			reader.isReadingRootFile = false
			for extensionDeclaration in Self.extensions(in: file) {
				let extendedType = extensionDeclaration.extendedType.trimmedDescription
				// A shipped file declares a type's other generated members beside its homes: only the functions a mock calls
				// by a generated name are read. A seam's initializer and a public mock's tier functions (`__safeDI_init`,
				// `__safeDI_mock`, `__safeDI_mockDefault`) are read as any other, so each side's must be among its homes.
				for member in extensionDeclaration.memberBlock.members {
					guard let function = member.decl.as(FunctionDeclSyntax.self), function.name.unescapedText.hasPrefix("__safeDI_") else { continue }
					try addHome(function, of: extendedType)
				}
			}
		}
		for file in [root] + homeFiles {
			for item in Self.topLevelItems(in: file) {
				guard let lines = MockProgramSyntaxReader.enteredPlacesLines(of: item), !item.is(VariableDeclSyntax.self) else { continue }
				let name = item.as(StructDeclSyntax.self)?.name.text ?? item.as(ClassDeclSyntax.self)?.name.text ?? ""
				reader.moduleEnteredDeclarations.append((name, lines))
			}
		}
		// What every configuration's initializer gives each field it does not take: a field read of a configuration left
		// default is its default, never a configuration's.
		var fieldDefaults = [String: [(text: String, expression: MockProgramExpression)]]()
		for file in [root] + homeFiles {
			for extensionDeclaration in Self.extensions(in: file) {
				for member in extensionDeclaration.memberBlock.members {
					guard let structure = member.decl.as(StructDeclSyntax.self), ["SafeDIMockConfiguration", "SafeDIOverrides"].contains(structure.name.text) else { continue }
					for case let initializer? in structure.memberBlock.members.map({ $0.decl.as(InitializerDeclSyntax.self) }) {
						for parameter in initializer.signature.parameterClause.parameters {
							guard let defaultValue = parameter.defaultValue?.value else { continue }
							let name = (parameter.secondName ?? parameter.firstName).unescapedText
							// A bare lowercase name in a default is a static member of the type the configuration is
							// nested in (`label: String = mockLabel` reads `A.mockLabel`), which no home or pair file
							// declares: it is one constant of that type, the same value on both sides.
							let staticMember = defaultValue.as(DeclReferenceExprSyntax.self).map(\.baseName.text).flatMap { $0.first?.isLowercase == true ? extensionDeclaration.extendedType.trimmedDescription + "." + $0 : nil }
							let text = staticMember ?? defaultValue.trimmedDescription
							guard fieldDefaults[name]?.contains(where: { $0.text == text }) != true else { continue }
							try fieldDefaults[name, default: []].append((text, staticMember.map { .literal($0) } ?? reader.expression(defaultValue)))
						}
					}
				}
			}
		}
		self.fieldDefaults = fieldDefaults
		var scopeBuilderFields = [String: [String: MockProgramScopeBuilderField]]()
		for file in [root] + homeFiles {
			for extensionDeclaration in Self.extensions(in: file) {
				Self.collectScopeBuilderFields(in: extensionDeclaration.memberBlock, of: extensionDeclaration.extendedType.trimmedDescription, extendedType: extensionDeclaration.extendedType.trimmedDescription, into: &scopeBuilderFields)
			}
		}
		self.scopeBuilderFields = scopeBuilderFields
		mockCount = mocks.count
		guard mockIndex < mocks.count, let body = mocks[mockIndex].body else { throw MockProgramFault(stage: "parse", line: nil, reason: "no mock() with a body") }
		let mock = mocks[mockIndex]
		reader.converter = SourceLocationConverter(fileName: "root", tree: root)
		reader.isReadingRootFile = true
		mockParameters = try mock.signature.parameterClause.parameters.map { try reader.parameter($0) }
		mockBody = try reader.statements(body.statements)
		mockIsolation = reader.mockIsolation
		// A function escapes where its name is read as a value, or called inside a closure.
		var escapingNames = Set<String>()
		final class EscapeVisitor: SyntaxVisitor {
			var escapingNames = Set<String>()
			/// The names that escape anywhere other than into a non-`Sendable` `Instantiator<T>`.
			var namesEscapingElsewhere = Set<String>()
			/// The names used as a value somewhere, rather than called.
			var namesUsedAsValues = Set<String>()
			override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
				var callee = Syntax(node)
				if let member = node.parent?.as(MemberAccessExprSyntax.self), member.declName.id == node.id {
					callee = Syntax(member)
				}
				let isCalled = callee.parent?.as(FunctionCallExprSyntax.self).map { $0.calledExpression.id == callee.id } ?? false
				var ancestor = node.parent
				var closure: ClosureExprSyntax?
				while let current = ancestor {
					if let found = current.as(ClosureExprSyntax.self) {
						closure = found
						break
					}
					ancestor = current.parent
				}
				if !isCalled {
					namesUsedAsValues.insert(node.baseName.unescapedText)
				}
				if !isCalled || closure != nil {
					escapingNames.insert(node.baseName.unescapedText)
					// Handed to an instantiator: called in the closure an `Instantiator<T> { … }` takes, or passed as its argument.
					// A use as a value inside that closure hands the function on to whatever the closure gives it to.
					let handedTo: FunctionCallExprSyntax? = if let closure {
						isCalled ? closure.parent?.as(FunctionCallExprSyntax.self) : nil
					} else {
						callee.parent?.as(LabeledExprSyntax.self)?.parent?.parent?.as(FunctionCallExprSyntax.self)
					}
					let isHandedToInstantiator = handedTo.map { Self.isNonSendableInstantiator($0.calledExpression) } ?? false
					if !isHandedToInstantiator {
						namesEscapingElsewhere.insert(node.baseName.unescapedText)
					}
				}
				return .visitChildren
			}

			/// Whether `type` is `Instantiator<T>`, the instantiator that is not `Sendable`.
			static func isNonSendableInstantiator(_ type: ExprSyntax) -> Bool {
				guard let specialized = type.as(GenericSpecializationExprSyntax.self) else { return false }
				return specialized.expression.as(DeclReferenceExprSyntax.self)?.baseName.text == "Instantiator"
			}
		}
		var namesEscapingElsewhere = Set<String>()
		var namesUsedAsValues = Set<String>()
		for syntax in [Syntax(body)] + homeFiles.map(Syntax.init) {
			let visitor = EscapeVisitor(viewMode: .sourceAccurate)
			visitor.walk(syntax)
			escapingNames.formUnion(visitor.escapingNames)
			namesEscapingElsewhere.formUnion(visitor.namesEscapingElsewhere)
			namesUsedAsValues.formUnion(visitor.namesUsedAsValues)
		}
		for function in reader.functions {
			function.escapes = escapingNames.contains(function.name)
			function.escapesOnlyIntoInstantiators = function.escapes && !namesEscapingElsewhere.contains(function.name)
			function.isOnlyCalled = !namesUsedAsValues.contains(function.name)
		}
		// The body's local structures and guard lines are known only once it is read: the texts are stored after them. A
		// guard line checks that a declaration exists, so the declarations guarded are compared, each once, wherever and
		// however often a text guards them.
		let guardedDeclarations = Set(reader.guardTexts).sorted()
		declarationTexts += reader.localStructureTexts
		declarationTexts += guardedDeclarations
		self.declarationTexts = declarationTexts
		// A guard line is what a caller's build checks; a local structure is the body's own.
		self.surfaceTexts = surfaceTexts + guardedDeclarations
		self.homes = homes
		self.overridesFieldTypes = overridesFieldTypes
		functionCount = reader.functionCount
	}

	/// Collects the fields of each `__safeDI_Builder` that `members` of the type `typeName` nest, at any depth.
	private static func collectScopeBuilderFields(in members: MemberBlockSyntax, of typeName: String, extendedType: String, into fields: inout [String: [String: MockProgramScopeBuilderField]]) {
		for member in members.members {
			if let structure = member.decl.as(StructDeclSyntax.self), structure.name.text == MockProgramScopeBuilderField.builderTypeName {
				for case let variable? in structure.memberBlock.members.map({ $0.decl.as(VariableDeclSyntax.self) }) {
					for binding in variable.bindings {
						guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.unescapedText, let type = binding.typeAnnotation?.type.as(FunctionTypeSyntax.self) else { continue }
						let result = type.returnClause.type.trimmedDescription
						let nestedSuffix = "." + MockProgramScopeBuilderField.builderTypeName + "<__safeDI_Built>"
						fields[typeName, default: [:]][name] = if result.hasSuffix(nestedSuffix) {
							.nested(extendedType + "." + result.dropLast(nestedSuffix.count))
						} else {
							.built
						}
					}
				}
			} else if let structure = member.decl.as(StructDeclSyntax.self) {
				collectScopeBuilderFields(in: structure.memberBlock, of: typeName + "." + structure.name.text, extendedType: extendedType, into: &fields)
			} else if let enumeration = member.decl.as(EnumDeclSyntax.self) {
				collectScopeBuilderFields(in: enumeration.memberBlock, of: typeName + "." + enumeration.name.text, extendedType: extendedType, into: &fields)
			}
		}
	}

	/// The items of `file` outside every declaration, also inside `#if` clauses.
	private static func topLevelItems(in file: SourceFileSyntax) -> [CodeBlockItemSyntax.Item] {
		var found = [CodeBlockItemSyntax.Item]()
		func visit(_ items: CodeBlockItemListSyntax) {
			for item in items {
				if let conditional = item.item.as(IfConfigDeclSyntax.self) {
					for clause in conditional.clauses {
						if case let .statements(statements) = clause.elements {
							visit(statements)
						}
					}
				} else {
					found.append(item.item)
				}
			}
		}
		visit(file.statements)
		return found
	}

	/// The extensions of `file`, also inside `#if` clauses.
	private static func extensions(in file: SourceFileSyntax) -> [ExtensionDeclSyntax] {
		var found = [ExtensionDeclSyntax]()
		func visit(_ items: CodeBlockItemListSyntax) {
			for item in items {
				if let extensionDeclaration = item.item.as(ExtensionDeclSyntax.self) {
					found.append(extensionDeclaration)
				} else if let conditional = item.item.as(IfConfigDeclSyntax.self) {
					for clause in conditional.clauses {
						if case let .statements(statements) = clause.elements {
							visit(statements)
						}
					}
				}
			}
		}
		visit(file.statements)
		return found
	}

	private static func signatureText(of function: FunctionDeclSyntax) -> String {
		var signature = function
		signature.body = nil
		return signature.trimmedDescription
	}

	/// What a caller of the mock reads of `declaration`, a member of the root's extension other than a `mock()`: `nil` for
	/// a private or file-private member; for a struct (`SafeDIOverrides`, a configuration), its header and its other
	/// members' views, sorted, since a caller names fields and never reads their order; for a function or an initializer,
	/// its signature, whose parameters keep their order; for a property, its declaration without its accessors or value;
	/// and any other declaration as written.
	static func surfaceText(of declaration: DeclSyntax) -> String? {
		let modifiers = declaration.asProtocol(WithModifiersSyntax.self)?.modifiers ?? []
		guard !modifiers.contains(where: { ["private", "fileprivate"].contains($0.name.text) }) else { return nil }
		if let structure = declaration.as(StructDeclSyntax.self) {
			let header = structure.with(\.memberBlock, MemberBlockSyntax(members: [])).trimmedDescription
			let members = structure.memberBlock.members.compactMap { surfaceText(of: $0.decl) }.sorted()
			return ([header] + members).joined(separator: "\n")
		} else if let function = declaration.as(FunctionDeclSyntax.self) {
			return signatureText(of: function)
		} else if var initializer = declaration.as(InitializerDeclSyntax.self) {
			initializer.body = nil
			return initializer.trimmedDescription
		} else if var property = declaration.as(VariableDeclSyntax.self) {
			property.bindings = PatternBindingListSyntax(property.bindings.map { $0.with(\.accessorBlock, nil).with(\.initializer, nil) })
			return property.trimmedDescription
		} else {
			return declaration.trimmedDescription
		}
	}
}

/// Lowers the syntax of a mock's text to `MockProgramStatement`s, failing on anything generated mock code does not write.
struct MockProgramSyntaxReader {
	let acceptsEnteredPlaces: ([String]) -> MockProgramEnteredForm?
	private(set) var functionCount = 0
	/// Every function read, for the facts that need the whole text.
	private(set) var functions = [MockProgramFunction]()
	/// Whether each function read so far reads the mocked type or awaits, by its declaration, nested functions' included:
	/// an enclosing function takes a nested function's answer instead of walking its body again, so reading a mock whose
	/// functions nest as deep as its tree stays linear in its text.
	private var touchesRootIsolationByDeclaration = [SyntaxIdentifier: Bool]()
	/// The type whose mock is read, and where its `mock()` runs.
	var rootTypeName: String?
	var mockIsolation = "nonisolated"
	/// The module's own declarations of the entered places' types, outside every mock, in the order its files declare them:
	/// where a shipped file's mock writes only the value with none entered.
	var moduleEnteredDeclarations = [(name: String, lines: [String])]()
	/// Where each function around the one being read runs.
	private var isolationStack = [String]()
	private var nextIdentifier = 0
	/// The structs a mock's body declares, such as the holder of a loop's overrides: compared as text, and made as
	/// configurations, whose fields are what they are made with.
	private(set) var localStructureTexts = [String]()
	private var localStructureNames = Set<String>()
	/// The lines that guard a module's generated code is compiled, as text.
	private(set) var guardTexts = [String]()

	init(acceptsEnteredPlaces: @escaping ([String]) -> MockProgramEnteredForm?) {
		self.acceptsEnteredPlaces = acceptsEnteredPlaces
	}

	/// The converter of the file being read, which gives each line a verdict names.
	var converter: SourceLocationConverter?
	/// Whether the file being read is the root's.
	var isReadingRootFile = false

	func line(of node: some SyntaxProtocol) -> Int {
		converter.map { node.startLocation(converter: $0).line } ?? 0
	}

	private func defect(_ node: some SyntaxProtocol, _ reason: String) -> MockProgramFault {
		var fault = fault(node, reason)
		fault.isTextDefect = true
		return fault
	}

	private func fault(_ node: some SyntaxProtocol, _ reason: String) -> MockProgramFault {
		MockProgramFault(stage: "read", line: line(of: node), reason: reason)
	}

	private mutating func identifier() -> Int {
		nextIdentifier += 1
		return nextIdentifier
	}

	mutating func function(_ declaration: FunctionDeclSyntax, homeType: String?) throws -> MockProgramFunction {
		guard declaration.genericParameterClause == nil, declaration.genericWhereClause == nil, declaration.signature.effectSpecifiers == nil, let body = declaration.body else {
			throw fault(declaration, "a function \(declaration.name.unescapedText) that is generic, effectful or has no body")
		}
		functionCount += 1
		var attributes = declaration.attributes.map(\.trimmedDescription)
		for modifier in declaration.modifiers {
			switch modifier.name.tokenKind {
			case .keyword(.static), .keyword(.private), .keyword(.fileprivate), .keyword(.internal), .keyword(.public):
				// Where a home is declared and who may call it change no value the comparison sees.
				break
			default:
				attributes.append(modifier.trimmedDescription)
			}
		}
		// A home is a static function of a type no fuzzer graph isolates, so where it states nothing it runs nonisolated.
		let isolation = attributes.contains("nonisolated") ? "nonisolated" : Self.globalActor(in: attributes) ?? (homeType != nil ? "nonisolated" : isolationStack.last ?? mockIsolation)
		isolationStack.append(isolation)
		let bodyStatements = try statements(body.statements)
		isolationStack.removeLast()
		final class RootIsolationVisitor: SyntaxVisitor {
			let rootTypeName: String?
			let touchesByNestedFunction: [SyntaxIdentifier: Bool]
			var touches = false
			init(rootTypeName: String?, touchesByNestedFunction: [SyntaxIdentifier: Bool]) {
				self.rootTypeName = rootTypeName
				self.touchesByNestedFunction = touchesByNestedFunction
				super.init(viewMode: .sourceAccurate)
			}

			override func visit(_: AwaitExprSyntax) -> SyntaxVisitorContinueKind {
				touches = true
				return .skipChildren
			}

			override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
				if node.baseName.unescapedText == rootTypeName {
					touches = true
				}
				return .visitChildren
			}

			override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
				// A nested function the reader read has its answer already, read from the same text.
				guard let nestedTouches = touchesByNestedFunction[node.id] else { return .visitChildren }
				touches = touches || nestedTouches
				return .skipChildren
			}
		}
		// The visitor is gone before the answers change, so recording this one copies none of them.
		let touchesRootIsolation = {
			let visitor = RootIsolationVisitor(rootTypeName: rootTypeName, touchesByNestedFunction: touchesRootIsolationByDeclaration)
			visitor.walk(body)
			return visitor.touches
		}()
		touchesRootIsolationByDeclaration[declaration.id] = touchesRootIsolation
		let function = try MockProgramFunction(
			identifier: identifier(),
			name: declaration.name.unescapedText,
			attributes: attributes.sorted(),
			parameters: declaration.signature.parameterClause.parameters.map { try parameter($0) },
			body: bodyStatements,
			line: line(of: declaration),
			homeType: homeType,
			isolation: isolation,
			touchesRootIsolation: touchesRootIsolation,
			isInRootFile: isReadingRootFile,
		)
		functions.append(function)
		return function
	}

	/// The global actor among `attributes`, such as `@MainActor`.
	static func globalActor(in attributes: [String]) -> String? {
		attributes.first { $0.hasPrefix("@") && $0.hasSuffix("Actor") }
	}

	/// An argument's label: `_:` labels nothing, as no label does.
	static func label(_ token: TokenSyntax?) -> String? {
		guard let text = token?.unescapedText, text != "_" else { return nil }
		return text
	}

	func parameter(_ parameter: FunctionParameterSyntax) throws -> MockProgramParameter {
		guard parameter.ellipsis == nil else { throw fault(parameter, "a variadic parameter") }
		let firstName = parameter.firstName.unescapedText
		let name = parameter.secondName?.unescapedText ?? firstName
		return MockProgramParameter(label: firstName == "_" ? nil : firstName, name: name, type: Self.spelled(parameter.type))
	}

	/// A type as one string with no space but the one after a comma or colon, so that two texts that spell one type alike
	/// compare equal.
	static func spelled(_ type: some SyntaxProtocol) -> String {
		var spelled = ""
		for token in type.tokens(viewMode: .sourceAccurate) {
			if !spelled.isEmpty, token.leadingTrivia.contains(where: \.isWhitespace) || spelled.last == "," || spelled.last == ":" {
				spelled += " "
			}
			spelled += token.text
		}
		return spelled
	}

	mutating func statements(_ items: CodeBlockItemListSyntax) throws -> [MockProgramStatement] {
		var statements = [MockProgramStatement]()
		var pendingEnteredLines = [String]()
		var pendingEnteredStart: Syntax?
		for item in items {
			// The entered places' declarations are read whole: the types, then the `let` of the value with none entered.
			if let lines = Self.enteredPlacesLines(of: item.item) {
				pendingEnteredStart = pendingEnteredStart ?? Syntax(item.item)
				pendingEnteredLines += lines
				if item.item.is(VariableDeclSyntax.self) {
					// A shipped file declares the entered places' types once for its module, outside every mock, and the mock
					// writes only the value with none entered: the module's declaration, then that value, must be a form the
					// generator writes, whose names the value's are.
					if pendingEnteredLines.count == 1, let named = [MockProgramEnteredForm.plain, .sendableBesidePlain].first(where: {
						pendingEnteredLines[0] == "let \($0.noneEnteredName) = \($0.enteredTypeName)(configuration: ())"
					}) {
						let ownTypes = moduleEnteredDeclarations.filter { named.declaredNames.contains($0.name) }
						let candidates = [moduleEnteredDeclarations, ownTypes].map { $0.flatMap(\.lines) + pendingEnteredLines }
						let accepts = acceptsEnteredPlaces
						guard let form = candidates.compactMap(accepts).first(where: { $0 == named }) else {
							throw defect(item, moduleEnteredDeclarations.isEmpty ? "the entered places are used, and the module declares none" : "the module declares the entered places in a form the generator never writes")
						}
						statements.append(.enteredPlaces(form))
						pendingEnteredLines = []
						pendingEnteredStart = nil
						continue
					}
					guard let form = acceptsEnteredPlaces(pendingEnteredLines) else {
						throw defect(pendingEnteredStart ?? Syntax(item.item), "the entered places are declared in a form the generator never writes")
					}
					statements.append(.enteredPlaces(form))
					pendingEnteredLines = []
					pendingEnteredStart = nil
				}
				continue
			}
			guard pendingEnteredLines.isEmpty else { throw defect(item, "the entered places are declared without the value with none entered") }
			if let structure = item.item.as(StructDeclSyntax.self) {
				guard structure.genericParameterClause == nil, structure.memberBlock.members.allSatisfy({ $0.decl.is(VariableDeclSyntax.self) }) else {
					throw fault(structure, "a struct with members other than stored properties")
				}
				localStructureNames.insert(structure.name.unescapedText)
				localStructureTexts.append(structure.trimmedDescription)
				continue
			}
			try statements.append(statement(item.item))
		}
		guard pendingEnteredLines.isEmpty else { throw defect(items, "the entered places are declared without the value with none entered") }
		return statements
	}

	/// The lines of an entered places' declaration, unindented: a struct or class named `__safeDI_…Configured`, `…Place`,
	/// `…Entered` or `__safeDI_Made`, or the `let` of `__safeDI_entered` or `__safeDI_sendableEntered`.
	static func enteredPlacesLines(of item: CodeBlockItemSyntax.Item) -> [String]? {
		let names = MockProgramEnteredForm.plain.declaredNames.union(MockProgramEnteredForm.sendableBesidePlain.declaredNames)
		let name: String? = if let structure = item.as(StructDeclSyntax.self) {
			structure.name.text
		} else if let classDeclaration = item.as(ClassDeclSyntax.self) {
			classDeclaration.name.text
		} else if let variable = item.as(VariableDeclSyntax.self), variable.bindings.count == 1, let pattern = variable.bindings.first?.pattern.as(IdentifierPatternSyntax.self) {
			pattern.identifier.unescapedText
		} else {
			nil
		}
		guard let name, names.contains(name) else { return nil }
		let lines = item.trimmedDescription.components(separatedBy: "\n")
		// Every line after the first is indented as the first line's statement is; take that indentation off.
		guard let indentation = lines.dropFirst().map({ $0.prefix(while: { $0 == " " }).count }).min() else { return lines }
		let outer = lines.dropFirst().last.map { $0.prefix(while: { $0 == " " }).count } ?? indentation
		return [lines[0]] + lines.dropFirst().map { String($0.dropFirst(min(outer, $0.prefix(while: { $0 == " " }).count))) }
	}

	/// The value of a block of one expression, a branch of an `if` whose condition is a value.
	mutating func onlyValue(of items: CodeBlockItemListSyntax, in node: ExprSyntax) throws -> MockProgramExpression {
		guard items.count == 1, let item = items.first, case let .expression(statement) = try statement(item.item) else {
			throw fault(node, "an `if` branch other than one value")
		}
		return statement
	}

	mutating func statement(_ item: CodeBlockItemSyntax.Item) throws -> MockProgramStatement {
		if let function = item.as(FunctionDeclSyntax.self) {
			return try .function(self.function(function, homeType: nil))
		}
		if let variable = item.as(VariableDeclSyntax.self) {
			guard variable.bindingSpecifier.tokenKind == .keyword(.let), variable.attributes.isEmpty, variable.modifiers.isEmpty, variable.bindings.count == 1,
			      let binding = variable.bindings.first, let pattern = binding.pattern.as(IdentifierPatternSyntax.self), let initializer = binding.initializer
			else { throw fault(variable, "a declaration other than one `let` with a value") }
			return try .binding(name: pattern.identifier.unescapedText, type: binding.typeAnnotation.map { Self.spelled($0.type) }, value: expression(initializer.value), line: line(of: variable))
		}
		if let returning = item.as(ReturnStmtSyntax.self) {
			guard let value = returning.expression else { throw fault(returning, "a `return` without a value") }
			return try .returning(expression(value))
		}
		if let expressionStatement = item.as(ExpressionStmtSyntax.self) {
			return try .expression(expression(expressionStatement.expression))
		}
		// `_ = value`: the value is evaluated, for what reading it does, and dropped.
		if let sequence = item.as(SequenceExprSyntax.self), sequence.elements.count == 3,
		   sequence.elements.first?.is(DiscardAssignmentExprSyntax.self) == true,
		   sequence.elements.dropFirst().first?.is(AssignmentExprSyntax.self) == true,
		   let value = sequence.elements.last
		{
			// `_ = T.__safeDI_…_mock_….self`: a line only the compiler reads, which guards that a module's generated code is
			// compiled. Compared as text, wherever it stands; the run does nothing.
			if let member = value.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "self" {
				guardTexts.append(item.trimmedDescription)
				return .expression(.literal("()"))
			}
			return try .expression(expression(value))
		}
		if let value = item.as(ExprSyntax.self) {
			return try .expression(expression(value))
		}
		throw fault(item, "a statement generated mock code does not write: \(item.trimmedDescription.prefix(60))")
	}

	mutating func expression(_ node: ExprSyntax) throws -> MockProgramExpression {
		if let reference = node.as(DeclReferenceExprSyntax.self) {
			guard reference.argumentNames == nil else { throw fault(node, "a reference with argument names") }
			return .name(reference.baseName.unescapedText, line: line(of: node))
		}
		if let member = node.as(MemberAccessExprSyntax.self) {
			let name = member.declName.baseName.unescapedText
			guard let base = member.base else { return .implicitMember(name) }
			if let chained = base.as(OptionalChainingExprSyntax.self) {
				return try .optionalMember(expression(chained.expression), name, line: line(of: node))
			}
			return try .member(expression(base), name, line: line(of: node))
		}
		if let call = node.as(FunctionCallExprSyntax.self) {
			// `value.map { … }` on an optional: the closure's value where there is a value, else `nil`.
			if let member = call.calledExpression.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "map", let base = member.base,
			   call.arguments.isEmpty, let trailing = call.trailingClosure, call.additionalTrailingClosures.isEmpty
			{
				let name = "__mapped\(identifier())"
				return try .ifLet(name: name, value: expression(base), then: [.expression(.call(.closure(closure(trailing)), [MockProgramArgument(label: nil, value: .name(name, line: line(of: node)))], line: line(of: node)))], else: [.expression(.nilLiteral)], line: line(of: node))
			}
			// `value?(…)`: the call where there is a value, else `nil`.
			if let chained = call.calledExpression.as(OptionalChainingExprSyntax.self) {
				let name = "__called\(identifier())"
				let arguments = try call.arguments.map { try MockProgramArgument(label: Self.label($0.label), value: expression($0.expression)) }
				guard call.trailingClosure == nil else { throw fault(node, "an optional call with a trailing closure") }
				return try .ifLet(name: name, value: expression(chained.expression), then: [.expression(.call(.name(name, line: line(of: node)), arguments, line: line(of: node)))], else: [.expression(.nilLiteral)], line: line(of: node))
			}
			// A struct the mock declares is made as a configuration.
			if let reference = call.calledExpression.as(DeclReferenceExprSyntax.self), localStructureNames.contains(reference.baseName.unescapedText) {
				let arguments = try call.arguments.map { try MockProgramArgument(label: Self.label($0.label), value: expression($0.expression)) }
				return .call(.implicitMember("init"), arguments, line: line(of: node))
			}
			var arguments = try call.arguments.map { try MockProgramArgument(label: Self.label($0.label), value: expression($0.expression)) }
			if let trailing = call.trailingClosure {
				try arguments.append(MockProgramArgument(label: nil, value: .closure(closure(trailing))))
			}
			guard call.additionalTrailingClosures.isEmpty else { throw fault(node, "a call with more than one trailing closure") }
			return try .call(expression(call.calledExpression), arguments, line: line(of: node))
		}
		if let specialized = node.as(GenericSpecializationExprSyntax.self) {
			return .typeName(Self.spelled(specialized))
		}
		if let closure = node.as(ClosureExprSyntax.self) {
			return try .closure(self.closure(closure))
		}
		// `if condition { value } else …`, whose condition the run knows: a place entered left out builds as the walk does.
		if let conditional = node.as(IfExprSyntax.self), conditional.conditions.count == 1, case let .expression(condition)? = conditional.conditions.first?.condition, let elseBody = conditional.elseBody {
			let otherwise: MockProgramExpression = switch elseBody {
			case let .codeBlock(block): try onlyValue(of: block.statements, in: node)
			case let .ifExpr(nested): try expression(ExprSyntax(nested))
			}
			return try .conditional(expression(condition), then: onlyValue(of: conditional.body.statements, in: node), else: otherwise, line: line(of: node))
		}
		if let conditional = node.as(IfExprSyntax.self) {
			guard conditional.conditions.count == 1, let binding = conditional.conditions.first?.condition.as(OptionalBindingConditionSyntax.self),
			      binding.bindingSpecifier.tokenKind == .keyword(.let), binding.typeAnnotation == nil,
			      let pattern = binding.pattern.as(IdentifierPatternSyntax.self), let elseBody = conditional.elseBody
			else { throw fault(node, "an `if` other than `if let name = value { … } else { … }`") }
			let otherwise: [MockProgramStatement] = switch elseBody {
			case let .codeBlock(block): try statements(block.statements)
			case let .ifExpr(nested): try [.expression(expression(ExprSyntax(nested)))]
			}
			let value: MockProgramExpression = if let initializer = binding.initializer {
				try expression(initializer.value)
			} else {
				.name(pattern.identifier.unescapedText, line: line(of: node))
			}
			return try .ifLet(name: pattern.identifier.unescapedText, value: value, then: statements(conditional.body.statements), else: otherwise, line: line(of: node))
		}
		// A sequence the parser leaves unfolded: `a ?? b`, `a` where it has a value, else `b`; and `condition ? a : b`.
		if let sequence = node.as(SequenceExprSyntax.self), sequence.elements.count == 3 {
			let elements = Array(sequence.elements)
			if elements[1].as(BinaryOperatorExprSyntax.self)?.operator.text == "??" {
				let name = "__coalesced\(identifier())"
				return try .ifLet(name: name, value: expression(elements[0]), then: [.expression(.name(name, line: line(of: node)))], else: [.expression(expression(elements[2]))], line: line(of: node))
			}
			// `value as T?`: a value made optional, which is the value.
			if let cast = elements[1].as(UnresolvedAsExprSyntax.self), cast.questionOrExclamationMark == nil {
				return try expression(elements[0])
			}
			if let ternary = elements[1].as(UnresolvedTernaryExprSyntax.self) {
				return try .conditional(expression(elements[0]), then: expression(ternary.thenExpression), else: expression(elements[2]), line: line(of: node))
			}
		}
		if node.is(NilLiteralExprSyntax.self) {
			return .nilLiteral
		}
		if node.is(IntegerLiteralExprSyntax.self) || node.is(BooleanLiteralExprSyntax.self) || node.is(StringLiteralExprSyntax.self) || node.is(FloatLiteralExprSyntax.self) {
			return .literal(node.trimmedDescription)
		}
		if let tuple = node.as(TupleExprSyntax.self) {
			if tuple.elements.isEmpty {
				return .literal("()")
			}
			if tuple.elements.count == 1, let only = tuple.elements.first {
				guard only.label == nil else { throw fault(node, "a tuple of one labeled element") }
				return try expression(only.expression)
			}
			return try .tuple(tuple.elements.map { try MockProgramArgument(label: Self.label($0.label), value: expression($0.expression)) })
		}
		if let type = node.as(TypeExprSyntax.self) {
			return .typeName(Self.spelled(type.type))
		}
		if node.is(OptionalChainingExprSyntax.self) {
			throw defect(node, "an optional chain that reads no member, which does not compile")
		}
		throw fault(node, "an expression generated mock code does not write: \(node.trimmedDescription.prefix(60))")
	}

	mutating func closure(_ node: ClosureExprSyntax) throws -> MockProgramClosure {
		var attributes = [String]()
		var parameterNames: [String]?
		if let signature = node.signature {
			attributes = signature.attributes.map(\.trimmedDescription)
			guard signature.capture == nil, signature.effectSpecifiers == nil, signature.returnClause == nil else {
				throw fault(node, "a closure with a capture list, effects or a return type")
			}
			switch signature.parameterClause {
			case let .simpleInput(names):
				parameterNames = names.map(\.name.text)
			case let .parameterClause(clause):
				parameterNames = clause.parameters.map { ($0.secondName ?? $0.firstName).unescapedText }
			case nil:
				parameterNames = attributes.isEmpty ? nil : []
			}
		}
		return try MockProgramClosure(identifier: identifier(), attributes: attributes.sorted(), parameterNames: parameterNames, body: statements(node.statements), line: line(of: node))
	}
}

extension TokenSyntax {
	/// The token's name without the backticks that let a keyword be one: `` `default` `` and `default` name one label.
	var unescapedText: String {
		text.hasPrefix("`") && text.hasSuffix("`") && text.count > 1 ? String(text.dropFirst().dropLast()) : text
	}
}
