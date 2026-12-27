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

import SwiftParser
import SwiftSyntax

/// Writes the sample values the comparator calls a path's builders with: one for the `ForwardedProperties` of each type
/// of the path's fixture that forwards a value, written from the fixture's own declarations, so that a test needs to
/// register none for its comparison to open the builder (`DifferentialValueOracle`).
///
/// Each opening evaluates its sample anew, and no two samples of a probe are the same value: a class instance has an
/// identity of its own, and a string, a number, a date or an identifier holds the number of its opening
/// (`differentialValueNumberedSample(_:)`), which the describer reads back. A `Bool` tells an opening from the one after
/// it alone. A closure, and an instance of a type that stores nothing, are samples like any other, but no reader can tell
/// two of them apart.
///
/// A protocol is sampled by the first type, by name, that declares its conformance and has a sample, and an enumeration
/// by its first case that has one. A type has no sample when none of its initializers can be called with samples, as one
/// that takes itself by value, a protocol nothing conforms to, or a type the probes cannot name because it is private or
/// declared outside the path. A builder that forwards such a value stays closed, which the describer writes.
struct DifferentialValueSampleWriter {
	/// - Parameter path: The path whose fixture files declare the types to sample.
	init(path: DifferentialValuePath) {
		var collector = DeclarationCollector(moduleNames: Set(path.modules.map(\.name)))
		// A path that forwards nothing needs no sample, and parsing is most of what writing one costs.
		let forwardsValues = path.modules.contains { $0.fixtureFiles.values.contains { $0.contains("@Forwarded") || $0.contains("@SafeDI.Forwarded") } }
		for module in path.modules where forwardsValues {
			let activeConditions = Set(module.activeCompilationConditions + ["DEBUG", module.mockConditionalCompilation].compactMap(\.self))
			for (_, contents) in module.fixtureFiles.sorted(by: { $0.key < $1.key }) {
				collector.collect(Parser.parse(source: Self.droppingTopLevelFunctions(of: contents)).statements, moduleName: module.name, activeConditions: activeConditions)
			}
		}
		collector.applyExtensions()
		moduleNames = collector.moduleNames
		typeNames = collector.typeNames
		declarationByName = collector.declarationByName
		aliasByName = collector.aliasByName
	}

	/// The sample of each type that forwards a value and has one, in the order of the types' names.
	var forwardedPropertiesSamples: [DifferentialValueSample] {
		typeNames.sorted().compactMap { typeName in
			guard let declaration = declarationByName[typeName], !declaration.forwardedProperties.isEmpty, declaration.isVisibleToTheProbes else { return nil }
			return forwardedPropertiesExpression(of: declaration, visiting: []).map { expression in
				DifferentialValueSample(type: "\(spelling(of: declaration)).ForwardedProperties", expression: expression)
			}
		}
	}

	/// The expression of a value of the standard type `name` that holds the number of the call it is made for, or `nil` for
	/// a type without one.
	static func numberedExpression(ofStandardType name: String) -> String? {
		numberedValueByTypeName[name].map { "differentialValueNumberedSample { (number: Int) -> \($0.type) in \($0.value) }" }
	}

	// MARK: Private

	private struct Parameter {
		let label: String?
		let type: TypeSyntax
		let hasDefault: Bool

		/// The type of what a call passes: an autoclosure’s result, which the call wraps itself.
		var argumentType: TypeSyntax {
			guard let attributed = type.as(AttributedTypeSyntax.self),
			      attributed.attributes.contains(where: { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "autoclosure" }),
			      let function = attributed.baseType.as(FunctionTypeSyntax.self)
			else { return type }
			return function.returnClause.type
		}
	}

	private struct Initializer {
		let parameters: [Parameter]
		let isFailable: Bool
		let throwsError: Bool
	}

	private struct EnumerationCase {
		let name: String
		let parameters: [Parameter]
	}

	private enum Kind {
		case referenceType
		case structure
		case enumeration
		case protocolType
	}

	private struct Declaration {
		let name: String
		let moduleName: String
		let kind: Kind
		let isVisibleToTheProbes: Bool
		let genericParameterNames: [String]
		var inheritedTypes: [TypeSyntax]
		var initializers = [Initializer]()
		/// Whether the type declares an initializer in its own declaration, which leaves it without an implicit one.
		var declaresInitializer = false
		/// The properties an implicit initializer takes, or `nil` when one of them is private.
		var memberwiseParameters: [Parameter]? = []
		var cases = [EnumerationCase]()
		var forwardedProperties = [Parameter]()
	}

	private struct Alias {
		let type: TypeSyntax
		let scope: String
	}

	/// A type as a declaration spells it, with the declaration it is spelled in and what that declaration's generic
	/// parameters stand for.
	private struct SpelledType {
		let type: TypeSyntax
		let scope: String
		let genericArguments: [String: String]
	}

	/// `source` without its top-level functions, which declare no type and can be most of a fixture: a tree built by hand
	/// calls every initializer in one. A function ends at the first line that is only its closing brace.
	private static func droppingTopLevelFunctions(of source: String) -> String {
		var isInsideFunction = false
		return source.split(separator: "\n", omittingEmptySubsequences: false).filter { line in
			guard !isInsideFunction else {
				isInsideFunction = line != "}"
				return false
			}
			isInsideFunction = line.hasPrefix("func ") && line.hasSuffix("{")
			return !isInsideFunction
		}.joined(separator: "\n")
	}

	private let moduleNames: Set<String>
	/// The names of the path's types, each through the types around it.
	private let typeNames: Set<String>
	private let declarationByName: [String: Declaration]
	private let aliasByName: [String: Alias]

	/// The type's name in the probes: through its module, so that a type of a framework the probes import is never meant,
	/// unless a type of the path hides a module by its name.
	private func spelling(of declaration: Declaration) -> String {
		moduleNames.contains(where: typeNames.contains) ? declaration.name : "\(declaration.moduleName).\(declaration.name)"
	}

	/// What a builder of `declaration` is called with: the one forwarded value, or a tuple of them in label order.
	private func forwardedPropertiesExpression(of declaration: Declaration, visiting: Set<String>) -> String? {
		let properties = declaration.forwardedProperties.sorted { ($0.label ?? "") < ($1.label ?? "") }
		guard let arguments = arguments(for: properties, scope: declaration.name, genericArguments: [:], visiting: visiting) else { return nil }
		return properties.count == 1
			? expression(of: SpelledType(type: properties[0].type, scope: declaration.name, genericArguments: [:]), visiting: visiting)
			: "(\(arguments))"
	}

	/// The arguments of a call that takes `parameters`, leaving out one with a default that has no sample, or `nil` when
	/// one without a default has none.
	private func arguments(for parameters: [Parameter], scope: String, genericArguments: [String: String], visiting: Set<String>) -> String? {
		var arguments = [String]()
		for parameter in parameters {
			if let value = expression(of: SpelledType(type: parameter.argumentType, scope: scope, genericArguments: genericArguments), visiting: visiting) {
				arguments.append(parameter.label.map { "\($0): \(value)" } ?? value)
			} else if !parameter.hasDefault {
				return nil
			}
		}
		return arguments.joined(separator: ", ")
	}

	private func expression(of spelled: SpelledType, visiting: Set<String>) -> String? {
		func sample(ofType type: TypeSyntax) -> String? {
			expression(of: SpelledType(type: type, scope: spelled.scope, genericArguments: spelled.genericArguments), visiting: visiting)
		}
		if let attributed = spelled.type.as(AttributedTypeSyntax.self) {
			// Swift makes a C function from a literal closure alone (“a C function pointer can only be formed from a reference
			// to a 'func' or a literal closure”), not from the closure that `differentialValueAction()` returns.
			if attributed.isCFunction, let function = attributed.baseType.as(FunctionTypeSyntax.self) {
				return sample(ofType: function.returnClause.type).map { Self.literalClosure(taking: function.parameters, returning: $0) }
			} else {
				return sample(ofType: attributed.baseType)
			}
		} else if let optional = spelled.type.as(OptionalTypeSyntax.self) {
			return sample(ofType: optional.wrappedType) ?? "nil"
		} else if let optional = spelled.type.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
			return sample(ofType: optional.wrappedType)
		} else if let function = spelled.type.as(FunctionTypeSyntax.self) {
			return sample(ofType: function.returnClause.type).map { $0 == "()" && function.parameters.isEmpty ? "differentialValueAction()" : Self.literalClosure(taking: function.parameters, returning: $0) }
		} else if let tuple = spelled.type.as(TupleTypeSyntax.self) {
			if tuple.elements.count == 1, let element = tuple.elements.first {
				return sample(ofType: element.type)
			} else {
				let elements = tuple.elements.map { Parameter(label: $0.firstName?.text, type: $0.type, hasDefault: false) }
				return arguments(for: elements, scope: spelled.scope, genericArguments: spelled.genericArguments, visiting: visiting).map { "(\($0))" }
			}
		} else if let array = spelled.type.as(ArrayTypeSyntax.self) {
			return sample(ofType: array.element).map { "[\($0)]" }
		} else if let dictionary = spelled.type.as(DictionaryTypeSyntax.self) {
			guard let key = sample(ofType: dictionary.key), let value = sample(ofType: dictionary.value) else { return nil }
			return "[\(key): \(value)]"
		} else if let constrained = spelled.type.as(SomeOrAnyTypeSyntax.self) {
			return sample(ofType: constrained.constraint)
		} else if let composition = spelled.type.as(CompositionTypeSyntax.self) {
			return conformingExpression(to: composition.elements.map(\.type), scope: spelled.scope, visiting: visiting)
		} else if let named = NamedType(spelled.type) {
			return expression(of: named, spelled: spelled, visiting: visiting)
		} else {
			return nil
		}
	}

	/// A closure that ignores what it takes and returns `value`.
	private static func literalClosure(taking parameters: TupleTypeElementListSyntax, returning value: String) -> String {
		"{ \(parameters.isEmpty ? "" : "\(parameters.map { _ in "_" }.joined(separator: ", ")) in ")\(value) }"
	}

	private func expression(of named: NamedType, spelled: SpelledType, visiting: Set<String>) -> String? {
		func argument(_ index: Int) -> String? {
			guard index < named.genericArguments.count else { return nil }
			return expression(of: SpelledType(type: named.genericArguments[index], scope: spelled.scope, genericArguments: spelled.genericArguments), visiting: visiting)
		}
		if let genericArgument = spelled.genericArguments[named.name] {
			return genericArgument
		} else if let owner = named.name.droppingSuffix(".ForwardedProperties"), let declaration = declaration(named: owner, from: spelled.scope) {
			return forwardedPropertiesExpression(of: declaration, visiting: visiting)
		} else if let alias = resolvedName(named.name, from: spelled.scope).flatMap({ aliasByName[$0] }) {
			return expression(of: SpelledType(type: alias.type, scope: alias.scope, genericArguments: [:]), visiting: visiting)
		} else if let declaration = declaration(named: named.name, from: spelled.scope) {
			let genericArguments = Dictionary(uniqueKeysWithValues: declaration.genericParameterNames.enumerated().compactMap { index, name in
				argument(index).map { (name, $0) }
			})
			return expression(building: declaration, genericArguments: genericArguments, visiting: visiting)
		} else {
			switch named.name.droppingPrefix("Swift.") ?? named.name.droppingPrefix("Foundation.") ?? named.name.droppingPrefix("SafeDI.") ?? named.name {
			case "Instantiator", "SendableInstantiator", "ErasedInstantiator", "SendableErasedInstantiator":
				// A builder a sample holds, or one handed to generated code, which passes it on: the describer never calls it.
				return "differentialValueSample(\(named.name) { _ in differentialValueUnreachableSample() })"
			case "LazilyInstantiated", "SendableLazilyInstantiated":
				return argument(0).map { "\(named.name) { \($0) }" }
			case "Optional":
				return argument(0) ?? "nil"
			case "Array", "Set", "ContiguousArray":
				return argument(0).map { "[\($0)]" }
			case "Dictionary":
				guard let key = argument(0), let value = argument(1) else { return nil }
				return "[\(key): \(value)]"
			case "Void":
				return "()"
			case "Bool":
				return "(differentialValueOpeningNumber() % 2 == 1)"
			case "AnyObject":
				return "differentialValueSample(DifferentialValueSampleObject())"
			case let name:
				return Self.numberedExpression(ofStandardType: name)
			}
		}
	}

	/// The value of a standard type that holds the sample's number, by the type's name.
	private static let numberedValueByTypeName: [String: (type: String, value: String)] = {
		let integers = ["Int", "Int32", "Int64", "UInt", "UInt32", "UInt64", "Double", "Float", "CGFloat"].map { ($0, (type: $0, value: "\($0)(1_000_000 + number)")) }
		let smallIntegers = ["Int8", "Int16", "UInt8", "UInt16"].map { ($0, (type: $0, value: "\($0)(truncatingIfNeeded: number)")) }
		let text = (type: "String", value: "\"sample \\(number)\"")
		return Dictionary(uniqueKeysWithValues: integers + smallIntegers + [
			("String", text),
			("Any", text),
			("AnyHashable", text),
			("Sendable", text),
			("Hashable", text),
			("Equatable", text),
			("Substring", (type: "Substring", value: "Substring(\(text.value))")),
			("TimeInterval", (type: "Double", value: "Double(1_000_000 + number)")),
			("Date", (type: "Foundation.Date", value: "Foundation.Date(timeIntervalSinceReferenceDate: Double(1_000_000 + number))")),
			("Data", (type: "Foundation.Data", value: "Foundation.Data(\(text.value).utf8)")),
			("URL", (type: "Foundation.URL", value: "Foundation.URL(fileURLWithPath: \"/sample-\\(number)\")")),
			("UUID", (type: "Foundation.UUID", value: "Foundation.UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, UInt8(truncatingIfNeeded: number >> 8), UInt8(truncatingIfNeeded: number)))")),
		])
	}()

	/// A value of `declaration`, built by an initializer or a case that can be called with samples, or of what conforms to
	/// it. An instance is known by its identity, so a class takes the initializer with the fewest parameters; a value is
	/// known by what it holds, so a structure and an enumeration take the one with the most.
	private func expression(building declaration: Declaration, genericArguments: [String: String], visiting: Set<String>) -> String? {
		guard !visiting.contains(declaration.name) else { return nil }
		let visiting = visiting.union([declaration.name])
		let spelling = spelling(of: declaration)
		switch declaration.kind {
		case .protocolType:
			return conformingExpression(toProtocolsNamed: [declaration.name], visiting: visiting)
		case .enumeration:
			guard declaration.isVisibleToTheProbes else { return nil }
			return declaration.cases.sorted { $0.parameters.count > $1.parameters.count }.lazy.compactMap { enumerationCase in
				enumerationCase.parameters.isEmpty
					? "\(spelling).\(enumerationCase.name)"
					: arguments(for: enumerationCase.parameters, scope: declaration.name, genericArguments: genericArguments, visiting: visiting).map { "\(spelling).\(enumerationCase.name)(\($0))" }
			}.first
		case .referenceType, .structure:
			guard declaration.isVisibleToTheProbes else { return nil }
			let built = initializers(of: declaration).sorted { declaration.kind == .structure ? $0.parameters.count > $1.parameters.count : $0.parameters.count < $1.parameters.count }.lazy.compactMap { initializer in
				arguments(for: initializer.parameters, scope: declaration.name, genericArguments: genericArguments, visiting: visiting).map { arguments in
					"\(initializer.throwsError ? "try! " : "")\(spelling)(\(arguments))\(initializer.isFailable ? "!" : "")"
				}
			}.first
			return declaration.kind == .structure ? built : built.map { "differentialValueSample(\($0))" }
		}
	}

	/// The initializers the probes can call: the type's own, its implicit one, or those it inherits.
	private func initializers(of declaration: Declaration) -> [Initializer] {
		if declaration.declaresInitializer {
			return declaration.initializers
		} else if declaration.kind == .structure {
			return declaration.initializers + (declaration.memberwiseParameters.map { [Initializer(parameters: $0, isFailable: false, throwsError: false)] } ?? [])
		} else {
			let superclass = declaration.inheritedTypes.lazy.compactMap(NamedType.init).compactMap { self.declaration(named: $0.name, from: declaration.name) }.first { $0.kind == .referenceType }
			return declaration.initializers + (superclass.map(initializers(of:)) ?? [Initializer(parameters: [], isFailable: false, throwsError: false)])
		}
	}

	private func conformingExpression(to types: [TypeSyntax], scope: String, visiting: Set<String>) -> String? {
		let names = types.compactMap(NamedType.init).filter { !["Sendable", "Swift.Sendable", "AnyObject"].contains($0.name) }
		let declarations = names.compactMap { declaration(named: $0.name, from: scope) }
		guard !declarations.isEmpty, declarations.count == names.count else { return nil }
		return conformingExpression(toProtocolsNamed: Set(declarations.map(\.name)), visiting: visiting)
	}

	/// A value of the first type, by name, that conforms to every protocol of `protocolNames` and has a sample.
	private func conformingExpression(toProtocolsNamed protocolNames: Set<String>, visiting: Set<String>) -> String? {
		typeNames.sorted().lazy
			.compactMap { declarationByName[$0] }
			.filter { $0.kind != .protocolType && protocolNames.isSubset(of: namesOfTypes(above: $0)) }
			.compactMap { expression(building: $0, genericArguments: [:], visiting: visiting) }
			.first
	}

	/// The names of the path's types `declaration` inherits from or conforms to, directly or through another, and its own.
	private func namesOfTypes(above declaration: Declaration) -> Set<String> {
		var names = Set<String>()
		var pending = [declaration]
		while let next = pending.popLast() {
			guard names.insert(next.name).inserted else { continue }
			pending += next.inheritedTypes.flatMap(Self.conformances(of:)).compactMap { self.declaration(named: $0.name, from: next.name) }
		}
		return names
	}

	private static func conformances(of type: TypeSyntax) -> [NamedType] {
		if let composition = type.as(CompositionTypeSyntax.self) {
			composition.elements.flatMap { conformances(of: $0.type) }
		} else if let attributed = type.as(AttributedTypeSyntax.self) {
			conformances(of: attributed.baseType)
		} else {
			NamedType(type).map { [$0] } ?? []
		}
	}

	private func declaration(named name: String, from scope: String) -> Declaration? {
		resolvedName(name, from: scope).flatMap { declarationByName[$0] }
	}

	/// The full name of the type or the type alias that `name` means in the type `scope`: one nested in it, or in a type
	/// around it, before one declared outside, whichever of the two the nearest is.
	private func resolvedName(_ name: String, from scope: String) -> String? {
		func isDeclared(_ name: String) -> Bool {
			declarationByName[name] != nil || aliasByName[name] != nil
		}
		var scope = scope.split(separator: ".")
		while !scope.isEmpty {
			let nestedName = (scope + [Substring(name)]).joined(separator: ".")
			if isDeclared(nestedName) {
				return nestedName
			} else {
				scope.removeLast()
			}
		}
		let components = name.split(separator: ".", maxSplits: 1)
		let nameInsideModule = components.count == 2 && moduleNames.contains(String(components[0])) ? String(components[1]) : nil
		return ([name] + [nameInsideModule].compactMap(\.self)).first(where: isDeclared)
	}

	// MARK: Reading declarations

	/// A type spelled by a name, through the types around it, with its generic arguments.
	private struct NamedType {
		init?(_ type: TypeSyntax) {
			guard let named = Self.named(type) else { return nil }
			self = named
		}

		private init(name: String, genericArguments: [TypeSyntax]) {
			self.name = name
			self.genericArguments = genericArguments
		}

		let name: String
		let genericArguments: [TypeSyntax]

		private static func named(_ type: TypeSyntax) -> NamedType? {
			if let attributed = type.as(AttributedTypeSyntax.self) {
				named(attributed.baseType)
			} else if let identifier = type.as(IdentifierTypeSyntax.self) {
				NamedType(name: identifier.name.text.withoutBackticks, genericArguments: types(of: identifier.genericArgumentClause))
			} else if let member = type.as(MemberTypeSyntax.self), let base = named(member.baseType) {
				NamedType(name: "\(base.name).\(member.name.text.withoutBackticks)", genericArguments: types(of: member.genericArgumentClause))
			} else {
				nil
			}
		}

		private static func types(of clause: GenericArgumentClauseSyntax?) -> [TypeSyntax] {
			clause?.arguments.compactMap { $0.argument.as(TypeSyntax.self) } ?? []
		}
	}

	private struct DeclarationCollector {
		init(moduleNames: Set<String>) {
			self.moduleNames = moduleNames
		}

		let moduleNames: Set<String>
		private(set) var typeNames = Set<String>()
		private(set) var declarationByName = [String: Declaration]()
		private(set) var aliasByName = [String: Alias]()
		/// The extensions read so far, which may stand before the types they extend.
		private var extensions = [(name: String, declaration: ExtensionDeclSyntax)]()

		/// Adds what each extension declares to the type it extends, once every type is read.
		mutating func applyExtensions() {
			for (name, extensionDeclaration) in extensions {
				declarationByName[name]?.inheritedTypes += extensionDeclaration.inheritanceClause?.inheritedTypes.map(\.type) ?? []
				for initializer in extensionDeclaration.memberBlock.members.compactMap({ $0.decl.as(InitializerDeclSyntax.self) }) where Self.isVisible(initializer.modifiers) {
					declarationByName[name]?.initializers.append(Self.initializer(initializer))
				}
			}
			extensions = []
		}

		mutating func collect(_ statements: CodeBlockItemListSyntax, moduleName: String, activeConditions: Set<String>) {
			for statement in statements {
				if let declaration = statement.item.as(DeclSyntax.self) {
					collect(declaration, scope: "", isScopeVisible: true, moduleName: moduleName, activeConditions: activeConditions)
				}
			}
		}

		private mutating func collect(_ declaration: DeclSyntax, scope: String, isScopeVisible: Bool, moduleName: String, activeConditions: Set<String>) {
			if let conditional = declaration.as(IfConfigDeclSyntax.self) {
				switch Self.activeClause(of: conditional, activeConditions: activeConditions)?.elements {
				case let .statements(statements):
					collect(statements, moduleName: moduleName, activeConditions: activeConditions)
				case let .decls(members):
					for member in members {
						collect(member.decl, scope: scope, isScopeVisible: isScopeVisible, moduleName: moduleName, activeConditions: activeConditions)
					}
				case .attributes, .postfixExpression, .switchCases, nil:
					break
				}
			} else if let alias = declaration.as(TypeAliasDeclSyntax.self) {
				aliasByName[Self.name(alias.name.text, in: scope)] = Alias(type: alias.initializer.value, scope: scope)
			} else if let extensionDeclaration = declaration.as(ExtensionDeclSyntax.self), let extendedType = NamedType(extensionDeclaration.extendedType) {
				let components = extendedType.name.split(separator: ".", maxSplits: 1)
				let name = components.count == 2 && moduleNames.contains(String(components[0])) ? String(components[1]) : extendedType.name
				extensions.append((name, extensionDeclaration))
				collectNested(in: extensionDeclaration.memberBlock, scope: name, isScopeVisible: Self.isVisible(extensionDeclaration.modifiers), moduleName: moduleName, activeConditions: activeConditions)
			} else if let type = declaration.as(ClassDeclSyntax.self) {
				collect(type, kind: .referenceType, genericParameters: type.genericParameterClause, scope: scope, isScopeVisible: isScopeVisible, moduleName: moduleName, activeConditions: activeConditions)
			} else if let type = declaration.as(ActorDeclSyntax.self) {
				collect(type, kind: .referenceType, genericParameters: type.genericParameterClause, scope: scope, isScopeVisible: isScopeVisible, moduleName: moduleName, activeConditions: activeConditions)
			} else if let type = declaration.as(StructDeclSyntax.self) {
				collect(type, kind: .structure, genericParameters: type.genericParameterClause, scope: scope, isScopeVisible: isScopeVisible, moduleName: moduleName, activeConditions: activeConditions)
			} else if let type = declaration.as(EnumDeclSyntax.self) {
				collect(type, kind: .enumeration, genericParameters: type.genericParameterClause, scope: scope, isScopeVisible: isScopeVisible, moduleName: moduleName, activeConditions: activeConditions)
			} else if let type = declaration.as(ProtocolDeclSyntax.self) {
				collect(type, kind: .protocolType, genericParameters: nil, scope: scope, isScopeVisible: isScopeVisible, moduleName: moduleName, activeConditions: activeConditions)
			}
		}

		private mutating func collect(_ type: some DeclGroupSyntax & NamedDeclSyntax, kind: Kind, genericParameters: GenericParameterClauseSyntax?, scope: String, isScopeVisible: Bool, moduleName: String, activeConditions: Set<String>) {
			let name = Self.name(type.name.text, in: scope)
			let isVisible = isScopeVisible && Self.isVisible(type.modifiers)
			var declaration = Declaration(
				name: name,
				moduleName: moduleName,
				kind: kind,
				isVisibleToTheProbes: isVisible,
				genericParameterNames: genericParameters?.parameters.map(\.name.text) ?? [],
				inheritedTypes: type.inheritanceClause?.inheritedTypes.map(\.type) ?? [],
			)
			for member in type.memberBlock.members {
				if let initializer = member.decl.as(InitializerDeclSyntax.self) {
					declaration.declaresInitializer = true
					if Self.isVisible(initializer.modifiers), initializer.signature.effectSpecifiers?.asyncSpecifier == nil {
						declaration.initializers.append(Self.initializer(initializer))
					}
				} else if let variable = member.decl.as(VariableDeclSyntax.self) {
					Self.read(variable, into: &declaration)
				} else if let enumerationCase = member.decl.as(EnumCaseDeclSyntax.self) {
					declaration.cases += enumerationCase.elements.map { element in
						EnumerationCase(name: element.name.text, parameters: element.parameterClause?.parameters.map { parameter in
							Parameter(label: parameter.firstName.flatMap { $0.text == "_" ? nil : $0.text }, type: parameter.type, hasDefault: parameter.defaultValue != nil)
						} ?? [])
					}
				}
			}
			typeNames.insert(name)
			declarationByName[name] = declaration
			collectNested(in: type.memberBlock, scope: name, isScopeVisible: isVisible, moduleName: moduleName, activeConditions: activeConditions)
		}

		private mutating func collectNested(in members: MemberBlockSyntax, scope: String, isScopeVisible: Bool, moduleName: String, activeConditions: Set<String>) {
			for member in members.members {
				collect(member.decl, scope: scope, isScopeVisible: isScopeVisible, moduleName: moduleName, activeConditions: activeConditions)
			}
		}

		/// Reads a stored property: whether a builder forwards it, and what an implicit initializer takes for it.
		private static func read(_ variable: VariableDeclSyntax, into declaration: inout Declaration) {
			guard !variable.modifiers.contains(where: { ["static", "class", "lazy"].contains($0.name.text) }) else { return }
			let isForwarded = variable.attributes.contains { $0.as(AttributeSyntax.self).flatMap { NamedType($0.attributeName) }.map { ["Forwarded", "SafeDI.Forwarded"].contains($0.name) } ?? false }
			for binding in variable.bindings where binding.accessorBlock == nil {
				guard let label = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { continue }
				if let type = binding.typeAnnotation?.type {
					let parameter = Parameter(label: label, type: type, hasDefault: binding.initializer != nil || (type.is(OptionalTypeSyntax.self) && variable.bindingSpecifier.text == "var"))
					if isForwarded {
						declaration.forwardedProperties.append(parameter)
					}
					guard binding.initializer == nil || variable.bindingSpecifier.text == "var" else { continue }
					if isVisible(variable.modifiers) {
						declaration.memberwiseParameters?.append(parameter)
					} else if !parameter.hasDefault {
						declaration.memberwiseParameters = nil
					}
				}
			}
		}

		private static func initializer(_ initializer: InitializerDeclSyntax) -> Initializer {
			Initializer(
				parameters: initializer.signature.parameterClause.parameters.filter { $0.ellipsis == nil }.map { parameter in
					Parameter(label: parameter.firstName.text == "_" ? nil : parameter.firstName.text, type: parameter.type, hasDefault: parameter.defaultValue != nil)
				},
				isFailable: initializer.optionalMark != nil,
				throwsError: initializer.signature.effectSpecifiers?.throwsClause != nil,
			)
		}

		private static func isVisible(_ modifiers: DeclModifierListSyntax) -> Bool {
			!modifiers.contains { ($0.name.text == "private" || $0.name.text == "fileprivate") && $0.detail == nil }
		}

		private static func name(_ name: String, in scope: String) -> String {
			scope.isEmpty ? name.withoutBackticks : "\(scope).\(name.withoutBackticks)"
		}

		/// The clause of an `#if` the module compiles, reading a condition that is one name, or a name negated. Any other
		/// condition counts as met.
		private static func activeClause(of conditional: IfConfigDeclSyntax, activeConditions: Set<String>) -> IfConfigClauseSyntax? {
			conditional.clauses.first { clause in
				guard let condition = clause.condition?.trimmedDescription else { return true }
				if let negated = condition.droppingPrefix("!") {
					return !activeConditions.contains(negated)
				} else {
					return !condition.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" } || activeConditions.contains(condition)
				}
			}
		}
	}
}

extension String {
	fileprivate var withoutBackticks: String {
		filter { $0 != "`" }
	}

	fileprivate func droppingPrefix(_ prefix: String) -> String? {
		hasPrefix(prefix) ? String(dropFirst(prefix.count)) : nil
	}

	fileprivate func droppingSuffix(_ suffix: String) -> String? {
		hasSuffix(suffix) ? String(dropLast(suffix.count)) : nil
	}
}

extension AttributedTypeSyntax {
	/// Whether the type is that of a C function, as `@convention(c) () -> Void` spells it.
	fileprivate var isCFunction: Bool {
		attributes.contains { attribute in
			guard let attribute = attribute.as(AttributeSyntax.self), attribute.attributeName.trimmedDescription == "convention" else { return false }
			return attribute.arguments?.trimmedDescription.hasPrefix("c") == true
		}
	}
}
