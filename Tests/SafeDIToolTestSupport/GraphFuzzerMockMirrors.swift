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
import SafeDICore

// MARK: - Properties and types as a fixture spells them

/// A property as SafeDI keys one: its label and its type, spelled as the base corpus's fixtures spell types, which
/// spell each type one way and never with `any`, so that two spellings are one type exactly when they are equal.
struct GraphFuzzerMirrorProperty: Hashable, Comparable, CustomStringConvertible {
	let label: String
	let type: String

	var description: String {
		"\(label): \(type)"
	}

	var isOptional: Bool {
		type.hasSuffix("?")
	}

	/// The property without its optional, as `Property.asUnwrappedProperty`.
	var unwrapped: GraphFuzzerMirrorProperty {
		isOptional ? GraphFuzzerMirrorProperty(label: label, type: String(type.dropLast())) : self
	}

	/// The by-value property that receives the instance of a lazily instantiated property, optional or not, as
	/// `Property.asLazilyInstantiatedInstanceProperty`: `nil` for any other property.
	var lazilyInstantiatedInstance: GraphFuzzerMirrorProperty? {
		guard let instanceType = GraphFuzzerMirrorTypes.lazilyInstantiatedInstanceType(of: unwrapped.type), !instanceType.hasSuffix("?") else { return nil }
		return GraphFuzzerMirrorProperty(label: label, type: instanceType)
	}

	/// The by-value property a forwarded or aliased lazily instantiated property offers, as
	/// `Property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding`: none for an optional one.
	var lazilyInstantiatedInstanceOfDeclaredBinding: GraphFuzzerMirrorProperty? {
		isOptional ? nil : lazilyInstantiatedInstance
	}

	/// The property as dependency cycle validation sees it, as `Property.asValidatedForDependencyCycles`: a lazily
	/// instantiated property as the constant it stands for, optional when the property is.
	var validatedForDependencyCycles: GraphFuzzerMirrorProperty {
		guard let instanceType = GraphFuzzerMirrorTypes.lazilyInstantiatedInstanceType(of: unwrapped.type) else { return self }
		return GraphFuzzerMirrorProperty(label: label, type: instanceType + (isOptional ? "?" : ""))
	}

	static func < (lhs: GraphFuzzerMirrorProperty, rhs: GraphFuzzerMirrorProperty) -> Bool {
		lhs.label != rhs.label ? lhs.label < rhs.label : lhs.type < rhs.type
	}

	/// `Property.precedesInMockOrder`: label, then the kind of property in `PropertyType`'s order, then type.
	func precedesInMockOrder(_ other: GraphFuzzerMirrorProperty) -> Bool {
		if label != other.label {
			label < other.label
		} else if GraphFuzzerMirrorTypes.kindOrder(of: type) != GraphFuzzerMirrorTypes.kindOrder(of: other.type) {
			GraphFuzzerMirrorTypes.kindOrder(of: type) < GraphFuzzerMirrorTypes.kindOrder(of: other.type)
		} else {
			self < other
		}
	}
}

/// What the mirror model reads from a type spelled as the base corpus spells it.
enum GraphFuzzerMirrorTypes {
	/// The wrapper's name and its generic arguments, split at the commas between them, or `nil` for a type that is not
	/// generic.
	static func generic(_ type: String) -> (name: String, arguments: [String])? {
		guard let open = type.firstIndex(of: "<"), type.hasSuffix(">") else { return nil }
		let inner = type[type.index(after: open)..<type.index(before: type.endIndex)]
		var arguments = [String]()
		var depth = 0
		var current = ""
		for character in inner {
			switch character {
			case "<", "(":
				depth += 1
				current.append(character)
			case ">" where current.hasSuffix("-"):
				// A function type's arrow closes nothing.
				current.append(character)
			case ">", ")":
				depth -= 1
				current.append(character)
			case "," where depth == 0:
				arguments.append(current.trimmingCharacters(in: .whitespaces))
				current = ""
			default:
				current.append(character)
			}
		}
		arguments.append(current.trimmingCharacters(in: .whitespaces))
		return (String(type[..<open]), arguments)
	}

	/// The label and type of each element of `tuple`, a tuple type whose every element is labeled.
	static func tupleElements(of tuple: String) -> [(label: String, type: String)] {
		// The same split as of generic arguments, inside parentheses rather than angle brackets.
		guard let elements = generic("<\(tuple.dropFirst().dropLast())>")?.arguments else { return [] }
		return elements.compactMap { element in
			guard let colon = element.firstIndex(of: ":") else { return nil }
			return (String(element[..<colon]), element[element.index(after: colon)...].trimmingCharacters(in: .whitespaces))
		}
	}

	/// The type the property builds, as `TypeDescription.asInstantiatedType`: without its optional, and the generic
	/// argument of a SafeDI wrapper, the second of an erased instantiator.
	static func instantiatedType(of type: String) -> String {
		let unwrapped = type.hasSuffix("?") ? String(type.dropLast()) : type
		guard let (name, arguments) = generic(unwrapped) else { return unwrapped }
		switch name {
		case "Instantiator", "SendableInstantiator", "LazilyInstantiated", "SendableLazilyInstantiated":
			return arguments.first.map(instantiatedType(of:)) ?? unwrapped
		case "ErasedInstantiator", "SendableErasedInstantiator":
			return arguments.count == 2 ? arguments[1] : unwrapped
		default:
			return unwrapped
		}
	}

	/// The instance type of a `LazilyInstantiated` or `SendableLazilyInstantiated`, which is not itself optional.
	static func lazilyInstantiatedInstanceType(of type: String) -> String? {
		guard let (name, arguments) = generic(type), name == "LazilyInstantiated" || name == "SendableLazilyInstantiated", arguments.count == 1 else { return nil }
		return arguments[0]
	}

	/// Whether a property of `type` is a constant or lazily instantiated, which a mock cannot build for a type with
	/// forwarded properties.
	static func isConstantOrLazilyInstantiated(_ type: String) -> Bool {
		let order = kindOrder(of: type)
		return order == 0 || order >= 5
	}

	static func isErasedInstantiator(_ type: String) -> Bool {
		let order = kindOrder(of: type)
		return order == 2 || order == 4
	}

	/// The position of the kind of a property of `type` in `Property.PropertyType`'s order.
	static func kindOrder(of type: String) -> Int {
		let unwrapped = type.hasSuffix("?") ? String(type.dropLast()) : type
		switch generic(unwrapped)?.name {
		case "Instantiator":
			return 1
		case "ErasedInstantiator":
			return 2
		case "SendableInstantiator":
			return 3
		case "SendableErasedInstantiator":
			return 4
		case "LazilyInstantiated":
			return 5
		case "SendableLazilyInstantiated":
			return 6
		default:
			return 0
		}
	}
}

// MARK: - The mirror model

/// The mock root a generated `mock()` builds for a mocked type of a base corpus graph, modeled from the fixture's
/// declarations: which dependencies the mock builds beside the mocked type, and in what order, by the rules the Manual
/// and CLAUDE.md state for `promoteMockRootScope` and `inOrderTheMockTreeFirstReceives`. It decides only which
/// siblings exist and their base order; what each receiver is handed is decided by the production generator, which
/// builds the mirror (`GraphFuzzerMockMirror`). A change to what a mock promotes, or to the order it promotes in,
/// changes this model in the same pull request: the oracle cross-checks the model against every generated mock it
/// compares (`mirrorModelDisagreesWithMock`), so a model left behind fails at once.
struct GraphFuzzerMockMirrorModel {
	/// `readsExistentialAndQualifiedSpellings` finds the scope of a type spelled `any P` or `Namespace.T` by `P` or `T`,
	/// as the seam and public mock corpora spell types: the base corpus spells neither, so its model leaves it `false`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	init(fixture: GraphFuzzerFixture, readsExistentialAndQualifiedSpellings: Bool = false) {
		self.readsExistentialAndQualifiedSpellings = readsExistentialAndQualifiedSpellings
		actorTypeNames = GraphFuzzerSourceLine.actorTypeNames(in: fixture.swiftFileContent)
		var types = [String: TypeDeclaration]()
		var typeOrder = [String]()
		var pendingArguments: String?
		var currentTypeName: String?
		for content in fixture.swiftFileContent {
			for line in GraphFuzzerSourceLine.lines(of: content) {
				switch line {
				case let .instantiableAttribute(arguments):
					pendingArguments = arguments
					currentTypeName = nil
				case let .typeDeclaration(name):
					let arguments = pendingArguments ?? ""
					pendingArguments = nil
					currentTypeName = name
					var additionalTypes = [String]()
					if let range = arguments.range(of: "fulfillingAdditionalTypes: [") {
						additionalTypes = arguments[range.upperBound...].prefix { $0 != "]" }
							.split(separator: ",")
							.map { $0.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ".self", with: "") }
					}
					let isMockOnly = arguments.contains("mockOnly: true")
					let customMockName = Self.customMockName(in: arguments)
					if let existing = types[name] {
						// A `mockOnly` declaration of a type with a production declaration is only that type's mock, which SafeDI
						// merges into the production declaration whichever it reads first.
						if isMockOnly, !existing.isMockOnly {
							types[name]?.customMockName = customMockName ?? existing.customMockName
							currentTypeName = nil
							continue
						} else if !isMockOnly, existing.isMockOnly {
							types[name] = TypeDeclaration(
								name: name,
								dependencies: [],
								isRoot: arguments.contains("isRoot: true"),
								generatesMock: arguments.contains("generateMock: true"),
								isExtension: false,
								additionalTypes: additionalTypes,
								customMockName: customMockName ?? existing.customMockName,
							)
							continue
						}
					}
					types[name] = TypeDeclaration(
						name: name,
						dependencies: [],
						isRoot: arguments.contains("isRoot: true"),
						generatesMock: arguments.contains("generateMock: true"),
						isExtension: false,
						additionalTypes: additionalTypes,
						isMockOnly: isMockOnly,
						customMockName: customMockName,
					)
					typeOrder.append(name)
				case let .instantiateMethod(parameters):
					guard let currentTypeName else { continue }
					types[currentTypeName]?.isExtension = true
					types[currentTypeName]?.instantiateParameters = GraphFuzzerOracle.topLevelParameters(parameters)
					for parameter in GraphFuzzerOracle.topLevelParameters(parameters) where !parameter.contains(" = ") {
						guard let colon = parameter.firstIndex(of: ":") else { continue }
						let names = parameter[..<colon].split(separator: " ")
						let property = GraphFuzzerMirrorProperty(
							label: String(names.last ?? ""),
							type: parameter[parameter.index(after: colon)...].trimmingCharacters(in: .whitespaces),
						)
						types[currentTypeName]?.dependencies.append(Dependency(property: property, attribute: "@Received", source: .received(onlyIfAvailable: false)))
					}
				case let .property(attribute, label, type):
					guard let currentTypeName else { continue }
					types[currentTypeName]?.dependencies.append(Dependency(
						property: GraphFuzzerMirrorProperty(label: label, type: type),
						attribute: attribute,
						source: Self.source(ofAttribute: attribute),
					))
				case .other:
					pendingArguments = nil
				}
			}
			currentTypeName = nil
		}
		// A type a `#SafeDIConfiguration` lists in `additionalMocksToGenerate` generates a mock too.
		for typeName in Self.additionalMocksToGenerate(in: fixture) {
			types[typeName]?.generatesMock = true
		}
		// The hand-written mock each type has: the method its `customMockName` names, or `mock`, that returns it.
		let handWrittenMocks = Self.handWrittenMocks(in: fixture)
		for name in typeOrder {
			let mockName = types[name]?.customMockName ?? "mock"
			types[name]?.handWrittenMock = handWrittenMocks.first { $0.name == mockName && $0.returnTypeName == name }
		}
		for (name, labels) in Self.initializerLabelsByTypeName(in: fixture) {
			types[name]?.initializerLabels = labels
		}
		self.types = types
		self.typeOrder = typeOrder
		var scopeTypeNameByType = [String: String]()
		for name in typeOrder {
			scopeTypeNameByType[name] = name
		}
		for name in typeOrder {
			for additionalType in types[name]?.additionalTypes ?? [] where scopeTypeNameByType[additionalType] == nil {
				scopeTypeNameByType[additionalType] = name
			}
		}
		self.scopeTypeNameByType = scopeTypeNameByType
		var concreteTypesByErasedType = [String: Set<String>]()
		for name in typeOrder {
			for dependency in types[name]?.dependencies ?? [] {
				guard case let .instantiated(fulfilledByType?, isErased) = dependency.source, isErased else { continue }
				let concreteType = GraphFuzzerMirrorTypes.instantiatedType(of: fulfilledByType)
				concreteTypesByErasedType[dependency.property.type, default: []].insert(concreteType)
				if let instance = dependency.property.lazilyInstantiatedInstance {
					concreteTypesByErasedType[instance.type, default: []].insert(concreteType)
				}
			}
		}
		erasedToConcreteType = concreteTypesByErasedType.compactMapValues { $0.count == 1 ? $0.first : nil }
	}

	/// How a dependency is declared.
	enum Source: Equatable {
		case instantiated(fulfilledByType: String?, isErased: Bool)
		case received(onlyIfAvailable: Bool)
		case aliased(fulfillingProperty: GraphFuzzerMirrorProperty, onlyIfAvailable: Bool)
		case forwarded
	}

	/// The instance types of the `LazilyInstantiated` properties that a type in a cycle of builders receives, as the wrapper
	/// or as its instance: a cycle is a type that builds itself again through the types its instantiated dependencies
	/// build, an erased instantiator's built type read as the type that fulfills it.
	var lazyInstanceTypeNamesReadInBuilderCycles: Set<String> {
		func typeName(fulfilling builtType: String) -> String? {
			types[builtType] != nil ? builtType : typeOrder.first { types[$0]?.additionalTypes.contains(builtType) == true }
		}
		var builtTypeNames = [String: [String]]()
		for name in typeOrder {
			builtTypeNames[name] = (types[name]?.dependencies ?? []).compactMap { dependency in
				guard case let .instantiated(fulfilledByType, _) = dependency.source else { return nil }
				return typeName(fulfilling: fulfilledByType ?? GraphFuzzerMirrorTypes.instantiatedType(of: dependency.property.type))
			}
		}
		func buildsItselfAgain(_ name: String) -> Bool {
			var visited = Set<String>()
			var pending = builtTypeNames[name] ?? []
			while let next = pending.popLast() {
				guard next != name else { return true }
				guard visited.insert(next).inserted else { continue }
				pending.append(contentsOf: builtTypeNames[next] ?? [])
			}
			return false
		}
		let lazyInstanceTypeNames = Set(types.values.flatMap(\.dependencies).compactMap(\.property.lazilyInstantiatedInstance?.type))
		var typeNamesReadInCycles = Set<String>()
		for name in typeOrder where buildsItselfAgain(name) {
			for dependency in types[name]?.dependencies ?? [] {
				let instanceType = dependency.property.lazilyInstantiatedInstance?.type ?? dependency.property.unwrapped.type
				if case .received = dependency.source, lazyInstanceTypeNames.contains(instanceType) {
					typeNamesReadInCycles.insert(instanceType)
				}
			}
		}
		return typeNamesReadInCycles
	}

	struct Dependency: Equatable {
		let property: GraphFuzzerMirrorProperty
		/// The attribute as the fixture spells it, which the mirror copies.
		let attribute: String
		let source: Source

		/// The properties the dependency puts in scope, as `Dependency.receivableProperties`.
		var receivableProperties: [GraphFuzzerMirrorProperty] {
			switch source {
			case .instantiated:
				[property] + [property.lazilyInstantiatedInstance].compactMap(\.self)
			case .aliased, .forwarded:
				[property] + [property.lazilyInstantiatedInstanceOfDeclaredBinding].compactMap(\.self)
			case .received:
				[property]
			}
		}
	}

	/// A hand-written mock method: its name, the type it returns, the label each of its parameters is passed by, and its
	/// parameters, each as declared.
	struct HandWrittenMock: Equatable {
		let name: String
		let returnTypeName: String
		let parameterLabels: [String]
		let parameters: [String]
	}

	struct TypeDeclaration {
		let name: String
		var dependencies: [Dependency]
		let isRoot: Bool
		/// Whether the module generates the type's `mock()`: by `generateMock: true`, or because a `#SafeDIConfiguration`
		/// lists it in `additionalMocksToGenerate`.
		var generatesMock: Bool
		var isExtension: Bool
		let additionalTypes: [String]
		/// The labels of the class's or actor's first initializer, in its order: empty for an extension.
		var initializerLabels = [String]()
		/// The parameters of an extension's `instantiate(…)`, each as declared.
		var instantiateParameters = [String]()
		/// Whether the model holds only a `mockOnly` declaration of the type.
		var isMockOnly = false
		/// The method `customMockName` names on any declaration of the type.
		var customMockName: String?
		/// The type's hand-written mock, which its generated `mock()` calls through to.
		var handWrittenMock: HandWrittenMock?

		var forwardedReceivableProperties: Set<GraphFuzzerMirrorProperty> {
			Set(dependencies.filter { $0.source == .forwarded }.flatMap(\.receivableProperties))
		}
	}

	/// A property a scope generates: a child it builds, or an alias it binds.
	enum PropertyToGenerate: Equatable {
		case instantiated(GraphFuzzerMirrorProperty, scopeTypeName: String, isErased: Bool)
		case aliased(GraphFuzzerMirrorProperty, fulfillingProperty: GraphFuzzerMirrorProperty, onlyIfAvailable: Bool)

		var property: GraphFuzzerMirrorProperty {
			switch self {
			case let .instantiated(property, _, _), let .aliased(property, _, _):
				property
			}
		}

		/// The by-value property of a lazily instantiated child or alias, as `Scope.PropertyToGenerate.lazilyInstantiatedInstanceProperty`.
		var lazilyInstantiatedInstance: GraphFuzzerMirrorProperty? {
			switch self {
			case let .instantiated(property, _, _):
				property.lazilyInstantiatedInstance
			case let .aliased(property, _, _):
				property.lazilyInstantiatedInstanceOfDeclaredBinding
			}
		}

		var receivableProperties: [GraphFuzzerMirrorProperty] {
			[property] + [lazilyInstantiatedInstance].compactMap(\.self)
		}
	}

	let types: [String: TypeDeclaration]
	/// The `@Instantiable` types in declaration order.
	let typeOrder: [String]
	/// The concrete type whose scope builds each type the module's declarations fulfill.
	let scopeTypeNameByType: [String: String]
	/// The concrete type a mock builds for an erased type, as `erasedToConcreteTypeMap`: the one concrete type the
	/// module's `erasedToConcreteExistential` declarations erase to it, keyed by both forms of a lazily instantiated one.
	let erasedToConcreteType: [String: String]
	let readsExistentialAndQualifiedSpellings: Bool
	/// The graph's `actor` types, whose mirrors hand their initializers values a region check cannot follow
	/// (`GraphFuzzerMockMirror.argumentBindings`).
	let actorTypeNames: Set<String>

	/// The concrete type whose scope builds `type`, or `nil` when no declaration fulfills it.
	func scopeTypeName(of type: String) -> String? {
		if let scopeTypeName = scopeTypeNameByType[type] {
			scopeTypeName
		} else if readsExistentialAndQualifiedSpellings {
			scopeTypeNameByType[Self.unqualifiedName(of: type)]
		} else {
			nil
		}
	}

	/// The method `customMockName: "…"` names in an `@Instantiable` attribute's `arguments`, if they name one.
	private static func customMockName(in arguments: String) -> String? {
		guard let range = arguments.range(of: "customMockName: \"") else { return nil }
		return String(arguments[range.upperBound...].prefix { $0 != "\"" })
	}

	/// The type names each `#SafeDIConfiguration` of `fixture` lists in `additionalMocksToGenerate`.
	private static func additionalMocksToGenerate(in fixture: GraphFuzzerFixture) -> [String] {
		fixture.swiftFileContent.flatMap { content in
			content.split(separator: "\n").flatMap { line -> [String] in
				guard let range = line.range(of: "#SafeDIConfiguration(additionalMocksToGenerate: [") else { return [] }
				return line[range.upperBound...].prefix { $0 != "]" }
					.split(separator: ",")
					.map { $0.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "\"")) }
			}
		}
	}

	/// The labels of the first initializer of each class and actor of `fixture`, which the draw writes on one line as
	/// `public init(<parameters>) {`.
	private static func initializerLabelsByTypeName(in fixture: GraphFuzzerFixture) -> [String: [String]] {
		var labelsByTypeName = [String: [String]]()
		for content in fixture.swiftFileContent {
			var typeName: String?
			for line in content.split(separator: "\n") {
				if let match = line.prefixMatch(of: #/(?:public )?(?:final class|actor) (\w+)/#) {
					typeName = String(match.1)
				} else if let currentTypeName = typeName, let match = line.wholeMatch(of: #/\t(?:public )?init\((.*)\) \{\}?/#) {
					labelsByTypeName[currentTypeName] = GraphFuzzerOracle.topLevelParameters(String(match.1)).compactMap { $0.split(separator: ":").first?.split(separator: " ").first.map(String.init) }
					typeName = nil
				}
			}
		}
		return labelsByTypeName
	}

	/// Each static method of `fixture` written on one line as `static func <name>(<parameters>) -> <Type> {`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	fileprivate static func handWrittenMocks(in fixture: GraphFuzzerFixture) -> [HandWrittenMock] {
		fixture.swiftFileContent.flatMap { content in
			content.split(separator: "\n").compactMap { line -> HandWrittenMock? in
				guard let start = line.range(of: "static func "),
				      let open = line[start.upperBound...].firstIndex(of: "("),
				      let close = line.range(of: ") -> ", options: .backwards),
				      line.hasSuffix(" {")
				else { return nil }
				let parameters = GraphFuzzerOracle.topLevelParameters(String(line[line.index(after: open)..<close.lowerBound]))
				return HandWrittenMock(
					name: String(line[start.upperBound..<open]),
					returnTypeName: String(line[close.upperBound...].dropLast(" {".count)),
					parameterLabels: parameters.compactMap { parameter in parameter.split(separator: ":").first?.split(separator: " ").first.map(String.init) },
					parameters: parameters,
				)
			}
		}
	}

	/// `type` without `any` and, unless it is generic, without the types it is nested in.
	static func unqualifiedName(of type: String) -> String {
		let withoutAny = type.hasPrefix("any ") ? String(type.dropFirst("any ".count)) : type
		guard !withoutAny.contains("<") else { return withoutAny }
		return String(withoutAny.split(separator: ".").last ?? Substring(withoutAny))
	}

	/// The properties the scope of `typeName` generates, in declaration order, as `createMockTypeDescriptionToScopeMapping`
	/// populates them: each instantiated dependency some scope builds, and each alias.
	func propertiesToGenerate(ofTypeNamed typeName: String) -> [PropertyToGenerate] {
		(types[typeName]?.dependencies ?? []).compactMap { dependency in
			switch dependency.source {
			case let .instantiated(fulfilledByType, isErased):
				let declaredType = GraphFuzzerMirrorTypes.instantiatedType(of: dependency.property.type)
				let builtScopeTypeName = fulfilledByType.map { scopeTypeName(of: declaredType) ?? scopeTypeName(of: GraphFuzzerMirrorTypes.instantiatedType(of: $0)) } ?? scopeTypeName(of: declaredType)
				return builtScopeTypeName.map { .instantiated(dependency.property, scopeTypeName: $0, isErased: isErased) }
			case let .aliased(fulfillingProperty, onlyIfAvailable):
				return .aliased(dependency.property, fulfillingProperty: fulfillingProperty, onlyIfAvailable: onlyIfAvailable)
			case .received, .forwarded:
				return nil
			}
		}
	}

	/// The properties a scope declares for the scopes beneath it, as `Scope.propertiesToDeclare`: those it generates
	/// and the instantiated dependencies no scope builds, each with the by-value form of a lazily instantiated one.
	func propertiesToDeclare(ofTypeNamed typeName: String, generating propertiesToGenerate: [PropertyToGenerate]) -> Set<GraphFuzzerMirrorProperty> {
		let generated = propertiesToGenerate.flatMap(\.receivableProperties)
		let notGenerated = (types[typeName]?.dependencies ?? []).filter { dependency in
			guard case .instantiated = dependency.source else { return false }
			return !propertiesToGenerate.contains { $0.property == dependency.property || $0.lazilyInstantiatedInstance == dependency.property }
		}
		return Set(generated + notGenerated.flatMap(\.receivableProperties))
	}

	// MARK: Received properties

	/// What a scope's tree receives from above it, as `collectReceivedProperties` collects it.
	struct ReceivedProperties {
		var received = Set<GraphFuzzerMirrorProperty>()
		/// The received properties every receiver receives only if available.
		var onlyIfAvailable = Set<GraphFuzzerMirrorProperty>()
	}

	/// Memoizes `receivedProperties(ofTypeNamed:)` as `ReceivedPropertiesCache` does: a walk that re-enters a scope
	/// whose walk is unfinished takes nothing from it, and a result that lacks what such scopes receive is reused only
	/// until the walk of any of them finishes.
	struct ReceivedPropertiesCache {
		var complete = [String: ReceivedProperties]()
		var unfinishedWalkDepths = [String: Int]()
		var incomplete = [String: (receivedProperties: ReceivedProperties, unfinishedWalkDepthsReentered: Set<Int>)]()

		/// The walk of `typeName` the cache answers, or `nil`: a finished walk, nothing from a walk still unfinished, with
		/// its depth, or a walk that lacks what scopes still being walked receive, until the walk of any of them finishes.
		func walk(ofTypeNamed typeName: String) -> (receivedProperties: ReceivedProperties, unfinishedWalkDepthsReentered: Set<Int>)? {
			if let complete = complete[typeName] {
				(complete, [])
			} else if let unfinishedWalkDepth = unfinishedWalkDepths[typeName] {
				(ReceivedProperties(), [unfinishedWalkDepth])
			} else if let incomplete = incomplete[typeName] {
				(incomplete.receivedProperties, incomplete.unfinishedWalkDepthsReentered)
			} else {
				nil
			}
		}
	}

	func receivedProperties(ofTypeNamed typeName: String, cache: inout ReceivedPropertiesCache) -> ReceivedProperties {
		walkReceivedProperties(ofTypeNamed: typeName, cache: &cache).receivedProperties
	}

	private func walkReceivedProperties(ofTypeNamed typeName: String, cache: inout ReceivedPropertiesCache) -> (receivedProperties: ReceivedProperties, unfinishedWalkDepthsReentered: Set<Int>) {
		if let cachedWalk = cache.walk(ofTypeNamed: typeName) {
			cachedWalk
		} else {
			walkReceivedPropertiesUncached(ofTypeNamed: typeName, cache: &cache)
		}
	}

	private func walkReceivedPropertiesUncached(ofTypeNamed typeName: String, cache: inout ReceivedPropertiesCache) -> (receivedProperties: ReceivedProperties, unfinishedWalkDepthsReentered: Set<Int>) {
		let walkDepth = cache.unfinishedWalkDepths.count
		cache.unfinishedWalkDepths[typeName] = walkDepth
		let propertiesToGenerate = propertiesToGenerate(ofTypeNamed: typeName)
		let propertiesToDeclare = propertiesToDeclare(ofTypeNamed: typeName, generating: propertiesToGenerate)
		let forwardedProperties = types[typeName]?.forwardedReceivableProperties ?? []
		var received = Set<GraphFuzzerMirrorProperty>()
		var onlyIfAvailable = Set<GraphFuzzerMirrorProperty>()
		var required = Set<GraphFuzzerMirrorProperty>()
		var unfinishedWalkDepthsReentered = Set<Int>()
		for case let .instantiated(_, childTypeName, _) in propertiesToGenerate {
			let walkedChild = walkReceivedProperties(ofTypeNamed: childTypeName, cache: &cache)
			unfinishedWalkDepthsReentered.formUnion(walkedChild.unfinishedWalkDepthsReentered)
			let childReceived = walkedChild.receivedProperties.received
			let childOnlyIfAvailable = walkedChild.receivedProperties.onlyIfAvailable
			// A forwarded `x: X` fulfills an `x: X?` beneath it, as a declared one does.
			let childReceivedFromAncestors = childReceived
				.subtracting(propertiesToDeclare)
				.subtracting(forwardedProperties)
				.filter { property in
					!property.isOptional || (!propertiesToDeclare.contains(property.unwrapped) && !forwardedProperties.contains(property.unwrapped))
				}
			received.formUnion(childReceivedFromAncestors)
			required.formUnion(childReceivedFromAncestors.subtracting(childOnlyIfAvailable))
			onlyIfAvailable.formUnion(childOnlyIfAvailable.filter { property in
				!propertiesToDeclare.contains(property.unwrapped) && !forwardedProperties.contains(property.unwrapped)
			})
		}
		for dependency in types[typeName]?.dependencies ?? [] {
			switch dependency.source {
			case let .received(isOnlyIfAvailable):
				received.insert(dependency.property)
				if isOnlyIfAvailable {
					onlyIfAvailable.insert(dependency.property)
				} else {
					required.insert(dependency.property)
				}
			case let .aliased(fulfillingProperty, isOnlyIfAvailable):
				guard !propertiesToDeclare.contains(fulfillingProperty), !forwardedProperties.contains(fulfillingProperty) else { continue }
				received.insert(fulfillingProperty)
				if isOnlyIfAvailable {
					onlyIfAvailable.insert(fulfillingProperty)
				} else {
					required.insert(fulfillingProperty)
				}
			case .instantiated, .forwarded:
				continue
			}
		}
		cache.unfinishedWalkDepths[typeName] = nil
		if !cache.incomplete.isEmpty {
			cache.incomplete = cache.incomplete.filter { !$0.value.unfinishedWalkDepthsReentered.contains(walkDepth) }
		}
		let receivedProperties = ReceivedProperties(received: received, onlyIfAvailable: onlyIfAvailable.subtracting(required))
		unfinishedWalkDepthsReentered.remove(walkDepth)
		if !unfinishedWalkDepthsReentered.isEmpty {
			cache.incomplete[typeName] = (receivedProperties, unfinishedWalkDepthsReentered)
			return (receivedProperties, unfinishedWalkDepthsReentered)
		} else {
			cache.complete[typeName] = receivedProperties
			return (receivedProperties, [])
		}
	}

	// MARK: The mock root

	/// What a mock builds beside its mocked type, as `promoteMockRootScope` builds it.
	struct MockRoot {
		/// The mock root's children: the mocked type's own, with a property its tree receives lazily rebuilt as that
		/// wrapper, then the promoted dependencies in the order the tree first receives them.
		let children: [PropertyToGenerate]
		/// How many of `children` are the mocked type's own.
		let ownChildCount: Int
		/// The received properties the tree requires.
		let required: Set<GraphFuzzerMirrorProperty>
		/// Every received property of the tree and of the promoted dependencies' trees.
		let received: Set<GraphFuzzerMirrorProperty>
		/// The types of the scopes the mock's tree reaches: the mocked type's, its children's, and the promoted
		/// dependencies' trees.
		let typeNamesInTree: [String]

		var promotedChildren: ArraySlice<PropertyToGenerate> {
			children[ownChildCount...]
		}

		/// `parameters`, a mock's, each with its type as the tree that receives it spells it: the tool writes a tuple's
		/// label `default` in backticks, which the declaration need not.
		func spelledAsReceived(_ parameters: [GraphFuzzerMirrorProperty]) -> [GraphFuzzerMirrorProperty] {
			let receivedInOrder = received.sorted()
			return parameters.map { parameter in
				received.contains(parameter) ? parameter : receivedInOrder.first {
					$0.label == parameter.label && $0.type.replacingOccurrences(of: "`", with: "") == parameter.type.replacingOccurrences(of: "`", with: "")
				} ?? parameter
			}
		}
	}

	/// The mock root of the mocked type `typeName`.
	func mockRoot(ofTypeNamed typeName: String, cache: inout ReceivedPropertiesCache) -> MockRoot {
		let initial = receivedProperties(ofTypeNamed: typeName, cache: &cache)
		var allReceived = initial.received
		var allOnlyIfAvailable = initial.onlyIfAvailable
		var allRequired = initial.received.subtracting(initial.onlyIfAvailable)
		var visitedScopes = Set<String>()
		var worklist = allRequired.sorted()
		let forwardedProperties = types[typeName]?.forwardedReceivableProperties ?? []
		func isForwarded(_ property: GraphFuzzerMirrorProperty) -> Bool {
			forwardedProperties.contains(property) || forwardedProperties.contains(property.unwrapped)
		}
		// The mocked type's own aliases, which a receive they provide reads: the alias's exact property, or the unwrapped
		// form of an optional receive (`ScopeGenerator.provides`). Nothing is promoted for such a receive.
		var mockedTypeAliasProperties = Set<GraphFuzzerMirrorProperty>()
		for case let .aliased(aliasProperty, _, _) in propertiesToGenerate(ofTypeNamed: typeName) {
			mockedTypeAliasProperties.insert(aliasProperty)
		}
		func isProvidedByMockedTypeAlias(_ property: GraphFuzzerMirrorProperty) -> Bool {
			mockedTypeAliasProperties.contains(property) || (property.isOptional && mockedTypeAliasProperties.contains(property.unwrapped))
		}
		var scopesBuiltForRequiredProperties = [GraphFuzzerMirrorProperty: String]()
		while let property = worklist.popLast() {
			guard !isForwarded(property),
			      !isProvidedByMockedTypeAlias(property),
			      let promotedScope = scopeToPromote(for: property)?.scopeTypeName
			else { continue }
			scopesBuiltForRequiredProperties[property] = promotedScope
			guard visitedScopes.insert(promotedScope).inserted else { continue }
			let scopeReceived = receivedProperties(ofTypeNamed: promotedScope, cache: &cache)
			allReceived.formUnion(scopeReceived.received)
			allOnlyIfAvailable.formUnion(scopeReceived.onlyIfAvailable)
			for newProperty in scopeReceived.received.subtracting(scopeReceived.onlyIfAvailable).sorted() where allRequired.insert(newProperty).inserted {
				worklist.append(newProperty)
			}
		}
		allOnlyIfAvailable.subtract(allRequired)

		// The mocked type's own property that its tree receives lazily is built as that wrapper.
		let lazilyInstantiatedPropertiesReceived = allReceived.map(\.unwrapped).filter { $0.lazilyInstantiatedInstance != nil }
		let ownChildren = propertiesToGenerate(ofTypeNamed: typeName).map { propertyToGenerate -> PropertyToGenerate in
			guard case let .instantiated(property, scopeTypeName, isErased) = propertyToGenerate,
			      let lazilyInstantiatedProperty = lazilyInstantiatedPropertiesReceived
			      	.filter({ $0.lazilyInstantiatedInstance == property })
			      	.min(by: { $0.precedesInMockOrder($1) })
			else { return propertyToGenerate }
			return .instantiated(lazilyInstantiatedProperty, scopeTypeName: scopeTypeName, isErased: isErased)
		}

		// One wrapper for both forms of a lazily instantiated label. A required wrapper provides its instance, so a
		// requirement of the instance promotes no wrapper of the other kind beside it.
		var requiredWrappersByInstance = [GraphFuzzerMirrorProperty: Set<GraphFuzzerMirrorProperty>]()
		for requiredProperty in allRequired where !requiredProperty.isOptional {
			guard let instanceProperty = requiredProperty.lazilyInstantiatedInstance else { continue }
			requiredWrappersByInstance[instanceProperty, default: []].insert(requiredProperty)
		}
		var lazilyInstantiatedPropertiesToPromote = Set<GraphFuzzerMirrorProperty>()
		var instancesOfLazilyInstantiatedProperties = Set(ownChildren.compactMap(\.lazilyInstantiatedInstance))
		for receivedProperty in allReceived {
			guard let instanceProperty = receivedProperty.lazilyInstantiatedInstance else { continue }
			let lazilyInstantiatedProperty = receivedProperty.unwrapped
			let optionalInstanceProperty = GraphFuzzerMirrorProperty(label: instanceProperty.label, type: instanceProperty.type + "?")
			let otherKindIsRequired = requiredWrappersByInstance[instanceProperty]?.contains { $0 != lazilyInstantiatedProperty } == true
			guard allRequired.contains(lazilyInstantiatedProperty)
				|| (!otherKindIsRequired && allRequired.contains(instanceProperty) && !isForwarded(instanceProperty))
				|| (!otherKindIsRequired && allRequired.contains(optionalInstanceProperty) && !isForwarded(optionalInstanceProperty)),
				scopeToPromote(for: lazilyInstantiatedProperty) != nil
			else { continue }
			lazilyInstantiatedPropertiesToPromote.insert(lazilyInstantiatedProperty)
			instancesOfLazilyInstantiatedProperties.insert(instanceProperty)
		}
		// Each other form of a label on its own, but an optional form beside its non-optional form.
		let propertiesToPromote = allReceived.union(lazilyInstantiatedPropertiesToPromote).filter { receivedProperty in
			(lazilyInstantiatedPropertiesToPromote.contains(receivedProperty) || !allOnlyIfAvailable.contains(receivedProperty))
				&& !isForwarded(receivedProperty)
				&& !isProvidedByMockedTypeAlias(receivedProperty)
				&& !instancesOfLazilyInstantiatedProperties.contains(receivedProperty.unwrapped)
		}
		var promotedChildren = [PropertyToGenerate]()
		for receivedProperty in propertiesToPromote.sorted() where receivedProperty.unwrapped == receivedProperty || !propertiesToPromote.contains(receivedProperty.unwrapped) {
			guard let (scopeTypeName, isErased) = scopeToPromote(for: receivedProperty) else { continue }
			promotedChildren.append(.instantiated(receivedProperty, scopeTypeName: scopeTypeName, isErased: isErased))
		}
		let orderedPromotedChildren = inOrderTheMockTreeFirstReceives(promotedChildren, walkingFrom: typeName, scopesBuiltForRequiredProperties: scopesBuiltForRequiredProperties)
		// The mock root can list a property twice – the mocked type's own, rebuilt as the wrapper a promoted dependency
		// receives, and that wrapper promoted – and builds only the first child for each property.
		let ownProperties = Set(ownChildren.map(\.property))
		let children = ownChildren + orderedPromotedChildren.filter { !ownProperties.contains($0.property) }

		var typeNamesInTree = [String]()
		var visitedTypeNames = Set<String>()
		var typeNamesToVisit = [typeName] + children.compactMap { child -> String? in
			guard case let .instantiated(_, scopeTypeName, _) = child else { return nil }
			return scopeTypeName
		}.reversed()
		while let typeNameToVisit = typeNamesToVisit.popLast() {
			guard visitedTypeNames.insert(typeNameToVisit).inserted else { continue }
			typeNamesInTree.append(typeNameToVisit)
			for case let .instantiated(_, childTypeName, _) in propertiesToGenerate(ofTypeNamed: typeNameToVisit).reversed() {
				typeNamesToVisit.append(childTypeName)
			}
		}
		return MockRoot(
			children: children,
			ownChildCount: ownChildren.count,
			required: allRequired,
			received: allReceived,
			typeNamesInTree: typeNamesInTree,
		)
	}

	/// The scope a mock builds a received `property` from when it promotes it, and whether it erases it, or `nil` when
	/// the mock cannot build it, as `scopeToPromote(for:)` and `mockCanBuild` decide.
	func scopeToPromote(for property: GraphFuzzerMirrorProperty) -> (scopeTypeName: String, isErased: Bool)? {
		let dependencyType = GraphFuzzerMirrorTypes.instantiatedType(of: property.type)
		let scope: (scopeTypeName: String, isErased: Bool)? = if let builtScopeTypeName = scopeTypeName(of: dependencyType) {
			(builtScopeTypeName, false)
		} else if let concreteType = erasedToConcreteType[property.type] ?? property.lazilyInstantiatedInstance.flatMap({ erasedToConcreteType[$0.type] }),
		          let builtScopeTypeName = scopeTypeName(of: concreteType)
		{
			(builtScopeTypeName, true)
		} else {
			nil
		}
		guard let scope, let builtType = types[scope.scopeTypeName] else { return nil }
		let builtTypeForwardedProperties = builtType.dependencies.filter { $0.source == .forwarded }
		if GraphFuzzerMirrorTypes.isErasedInstantiator(property.type), !builtTypeForwardedProperties.isEmpty {
			// A mock builds an erased instantiator whose first generic argument is the type of the only forwarded property
			// or names the typealias. The tuples the fuzzer draws have elements that are not one bare name, and a mock takes
			// an erased instantiator of such a tuple as a parameter.
			guard let firstArgument = GraphFuzzerMirrorTypes.generic(property.unwrapped.type)?.arguments.first,
			      builtTypeForwardedProperties.count == 1
			      ? firstArgument == builtTypeForwardedProperties[0].property.type
			      : firstArgument == "\(scope.scopeTypeName).ForwardedProperties"
			else { return nil }
		}
		guard !GraphFuzzerMirrorTypes.isConstantOrLazilyInstantiated(property.type) || builtTypeForwardedProperties.isEmpty else { return nil }
		return scope
	}

	/// The promoted children in the order the mock's tree first receives them, as `inOrderTheMockTreeFirstReceives`
	/// orders them: a walk of the mocked type's dependencies in declaration order, then each child's tree depth first,
	/// each scope once, then the trees of the scopes the mock builds for required receives, in the order the walk met
	/// those receives.
	private func inOrderTheMockTreeFirstReceives(
		_ promotedChildren: [PropertyToGenerate],
		walkingFrom mockedTypeName: String,
		scopesBuiltForRequiredProperties: [GraphFuzzerMirrorProperty: String],
	) -> [PropertyToGenerate] {
		var promotedChildIndexByReceivedProperty = [GraphFuzzerMirrorProperty: Int]()
		for (index, promotedChild) in promotedChildren.enumerated() {
			for receivableProperty in promotedChild.receivableProperties {
				promotedChildIndexByReceivedProperty[receivableProperty.unwrapped] = index
			}
		}
		var orderedIndices = [Int]()
		var orderedIndexSet = Set<Int>()
		var walkedScopes = Set<String>()
		var receivedProperties = [GraphFuzzerMirrorProperty]()
		func walk(_ rootTypeName: String) {
			var scopesToWalk = [rootTypeName]
			while let scope = scopesToWalk.popLast() {
				guard orderedIndices.count < promotedChildren.count else { return }
				guard walkedScopes.insert(scope).inserted else { continue }
				for dependency in types[scope]?.dependencies ?? [] {
					let receivedProperty: GraphFuzzerMirrorProperty? = switch dependency.source {
					case .received:
						dependency.property
					case let .aliased(fulfillingProperty, _):
						fulfillingProperty
					case .instantiated, .forwarded:
						nil
					}
					if let receivedProperty {
						receivedProperties.append(receivedProperty)
						if let index = promotedChildIndexByReceivedProperty[receivedProperty.unwrapped], orderedIndexSet.insert(index).inserted {
							orderedIndices.append(index)
						}
					}
				}
				let firstChildIndex = scopesToWalk.endIndex
				for case let .instantiated(_, childTypeName, _) in propertiesToGenerate(ofTypeNamed: scope) {
					scopesToWalk.append(childTypeName)
				}
				scopesToWalk[firstChildIndex...].reverse()
			}
		}
		walk(mockedTypeName)
		var receivedPropertyIndex = 0
		while orderedIndices.count < promotedChildren.count, receivedPropertyIndex < receivedProperties.count {
			if let builtScope = scopesBuiltForRequiredProperties[receivedProperties[receivedPropertyIndex]] {
				walk(builtScope)
			}
			receivedPropertyIndex += 1
		}
		return orderedIndices.map { promotedChildren[$0] }
	}

	private static func source(ofAttribute attribute: String) -> Source {
		if attribute.hasPrefix("@Instantiated") {
			let fulfilledByType = attribute.range(of: "fulfilledByType: \"").map { range in
				String(attribute[range.upperBound...].prefix { $0 != "\"" })
			}
			return .instantiated(fulfilledByType: fulfilledByType, isErased: attribute.contains("erasedToConcreteExistential: true"))
		} else if attribute.hasPrefix("@Forwarded") {
			return .forwarded
		} else if let labelRange = attribute.range(of: "fulfilledByDependencyNamed: \""), let typeRange = attribute.range(of: "ofType: ") {
			let label = String(attribute[labelRange.upperBound...].prefix { $0 != "\"" })
			var type = String(attribute[typeRange.upperBound...].prefix { $0 != "," && $0 != ")" })
			if type.hasSuffix(".self") {
				type.removeLast(".self".count)
			}
			return .aliased(fulfillingProperty: GraphFuzzerMirrorProperty(label: label, type: type), onlyIfAvailable: attribute.contains("onlyIfAvailable: true"))
		} else {
			return .received(onlyIfAvailable: attribute.contains("onlyIfAvailable: true"))
		}
	}
}

// MARK: - Mirrors

/// Why the value oracle compares no mirror for a type of an accepted base corpus graph whose `mock()` the tool
/// generated, each pinned by count (`SafeDIToolGraphFuzzerTests.corpusValueOracleSkipCounts`).
enum GraphFuzzerMirrorSkip: String, CaseIterable, Comparable {
	/// The mock takes a parameter without a default value that the mirror cannot forward as the mock binds it – one
	/// that is neither a value the mocked type forwards nor a dependency its tree receives by that label and type, such
	/// as one the mock names apart from another of its label – or of a type the harness has no sample of
	/// (`GraphFuzzerSampleValues`). A value the mocked type forwards whose parameter defaults to its type's hand-written
	/// mock is skipped so too, since the mock is handed no sample of it and no production declaration builds it for the
	/// mirror. A mock that takes such a parameter because no app can hold its tree is `treeNoAppCanHold`.
	case requiredParameter
	/// The mock takes a parameter the mirror cannot forward, and no app can hold its tree: a type in it instantiates a
	/// type no declaration of the module builds, or the mocked type, or a value the mock takes, holds an instance of
	/// itself by value, directly or through others, so that making the first one takes another. A value of a protocol
	/// counts as the one type of the graph that fulfills it: a class of the app's own, which could be handed in too, is
	/// not considered.
	case treeNoAppCanHold
	/// The mock root's scope holds two forms of one label, which the mock names apart (`x_X`, `x_Instantiator__X`),
	/// and one production scope cannot declare.
	case twoFormsOfOneLabel
	/// A type in the mock's tree requires the optional form of a property, by a receive or by a required alias, whose
	/// closest declaration, in the mock root's scope or beneath it, is the non-optional form: a mock hands it the
	/// non-optional value it binds, as the Manual states for a promoted dependency, while production fulfills a required
	/// optional receive only with an optional property or a forwarded one, which a root does not have, so no production
	/// scope builds the tree.
	case requiredOptionalReceiveOfNonOptionalDeclaration
	/// A type in the mock's tree requires an `onlyIfAvailable` alias whose fulfilling property, or that of an alias in
	/// its chain, nothing builds: a mock binds every property its tree receives only if available, to an override, so
	/// it creates the alias, which production does not create, and rejects the receive.
	case requiredReceiveOfUncreatedAlias

	/// Whether no production scope builds the mock's tree, so that a mirror is impossible rather than missing.
	var isOfTreeProductionCannotBuild: Bool {
		switch self {
		case .treeNoAppCanHold, .requiredOptionalReceiveOfNonOptionalDeclaration, .requiredReceiveOfUncreatedAlias:
			true
		case .requiredParameter, .twoFormsOfOneLabel:
			false
		}
	}

	static func < (lhs: GraphFuzzerMirrorSkip, rhs: GraphFuzzerMirrorSkip) -> Bool {
		lhs.rawValue < rhs.rawValue
	}
}

/// A shape a compared pair shows, read from the mirror model (mirrored pairs) or from the root's production tree (root
/// pairs), each pinned by the number of compared pairs that show it (`SafeDIToolGraphFuzzerTests.corpusValueOracleShapeCounts`):
/// the evidence that the corpus judges the combination by value, not only each of its features.
enum GraphFuzzerValueOracleShape: String, CaseIterable, Comparable {
	/// Root pairs: a type the root's tree builds is received by two or more types beneath its declaration.
	case rootTreePropertyReceivedByTwoOrMoreTypes
	/// Root pairs: a label and type declared by two scopes of the root's tree, one beneath the other, with a receiver of
	/// it beneath both, which must get the nearer one.
	case rootTreeLabelDeclaredAtTwoDepthsAboveReceiver
	/// Mirrored pairs: a dependency the mock builds beside the mocked type that two or more types of its tree receive.
	case promotedDependencyReceivedByTwoOrMoreTypes
	/// Mirrored pairs: an `onlyIfAvailable` alias in the mock's tree whose fulfilling property the mock builds beside the
	/// mocked type.
	case onlyIfAvailableAliasOfPromotedDependency
	/// Mirrored pairs: a required alias in the mock's tree whose fulfilling property the mock builds beside the mocked
	/// type.
	case requiredAliasOfPromotedDependency
	/// Mirrored pairs: a lazily instantiated dependency the mock builds beside the mocked type whose label its tree also
	/// receives in another form: by value, optional, or only if available.
	case promotedWrapperReceivedInAnotherForm
	/// Mirrored pairs: the mocked type's own property, which a dependency the mock builds beside it receives lazily,
	/// built as that wrapper.
	case ownPropertyRebuiltAsWrapper
	/// Mirrored pairs: the mocked type receives by value the instance of a lazily instantiated dependency the mock
	/// builds beside it.
	case instanceOfPromotedWrapperPassedToMockedType
	/// Mirrored pairs: an `onlyIfAvailable` receive in a type of the mock's tree other than the mocked type – its own
	/// children's trees or a promoted dependency's – of a property nothing in the tree declares and no promoted dependency
	/// provides, so the mock binds it to an `onlyIfAvailable` override and the receiver gets `nil`.
	case onlyIfAvailableReceiveInMockedTypesTreeLeftUnbuilt

	static func < (lhs: GraphFuzzerValueOracleShape, rhs: GraphFuzzerValueOracleShape) -> Bool {
		lhs.rawValue < rhs.rawValue
	}
}

/// A root of the value-oracle fixture whose production tree is a mocked type's mock root: it declares what the
/// generated `mock()` builds beside the mocked type – the mocked type's own children and aliases, then the dependencies
/// the mock builds for its tree, in the order the tree first receives them – and builds the mocked type by hand from
/// them, storing it as `differentialMirrorValue`. The production generator builds the declarations, so each receiver
/// is handed what production hands it, which the comparator then compares with what the mock hands it.
struct GraphFuzzerMockMirror: Equatable {
	struct Declaration: Equatable {
		/// The property an alias declaration refers to, as the mirror writes it, and whether it is `onlyIfAvailable`.
		struct Alias: Equatable {
			let fulfillingProperty: GraphFuzzerMirrorProperty
			let onlyIfAvailable: Bool
		}

		let attribute: String
		let property: GraphFuzzerMirrorProperty
		/// `nil` for a declaration that is not an alias.
		var alias: Alias?
		/// The concrete type whose scope builds the declaration, `nil` for an alias.
		var builtTypeName: String?
	}

	let mockedTypeName: String
	let name: String
	let declarations: [Declaration]
	/// The expression building the mocked type from the declarations.
	let construction: String
	/// The locals the construction reads for an actor's arguments, each declared `nonisolated(unsafe)` before it: the
	/// mirror's values are in its initializer's region, which Swift 6 does not let it send to an actor's initializer,
	/// though the mirror, as production, hands the actor each value and keeps none it uses afterwards. Empty for a type
	/// that is no actor.
	var argumentBindings = [String]()
	let shapes: Set<GraphFuzzerValueOracleShape>
	/// The arguments of the mock's required parameters, each a sample value, in the mock's order: empty for a mock that
	/// takes none.
	var mockArguments = [String]()
	/// The sample of the mirror's `ForwardedProperties`, the same values the mock is handed, or `nil` for a mirror that
	/// forwards nothing.
	var forwardedPropertiesSample: String?
	/// The fields of the mock's `SafeDIOverrides` that take a value its tree receives only if available and nothing
	/// provides, each set to a sample the mirror forwards under the same label: empty for a mirror of the mock called
	/// without overrides.
	var optionalValueArguments = [String]()
	/// Whether the mirror is a `@MainActor` class, as a parent of a tree that only the main actor may build is. Its mock
	/// is compared with nothing set: no override probe calls it, which no count says.
	var isMainActorIsolated = false

	/// Whether the mirror forwards the mock's required parameters, so that a root of its own builds it.
	var isForwarding: Bool {
		declarations.contains { $0.attribute == "@Forwarded" }
	}

	/// The probe expression of the feature side of the mirror's pair.
	var featureExpression: String {
		evaluated("\(mockedTypeName).mock(\((mockArguments + optionalValueOverrides).joined(separator: ", ")))")
	}

	/// `expression` as a probe, which runs on the main thread in nonisolated code, evaluates it.
	private func evaluated(_ expression: String) -> String {
		isMainActorIsolated ? "MainActor.assumeIsolated { \(expression) }" : expression
	}

	/// The name of the mirror's pair.
	var pairName: String {
		"\(mockedTypeName).mock(\(optionalValueArguments.isEmpty ? "" : "safeDIOverrides: every value received only if available"))"
	}

	/// The argument that hands the mock `optionalValueArguments`, none when it has none.
	private var optionalValueOverrides: [String] {
		optionalValueArguments.isEmpty ? [] : ["safeDIOverrides: .init(\(optionalValueArguments.joined(separator: ", ")))"]
	}

	/// The probe expression of the known-right side of the mirror's pair: the mirror's value.
	var knownRightExpression: String {
		evaluated("\(knownRightConstruction).\(Self.valueLabel)")
	}

	/// The expression that builds the mirror: the mirror itself, a root, or, when it forwards the mock's required
	/// parameters, a root of its own, with the sample values the mock takes.
	var knownRightConstruction: String {
		if let forwardedPropertiesSample {
			"\(hostName)().\(Self.builderLabel).instantiate(\(forwardedPropertiesSample))"
		} else {
			"\(name)()"
		}
	}

	/// The root that builds a forwarding mirror through an instantiator.
	var hostName: String {
		"\(name)Host"
	}

	/// The label of the stored property that holds the mocked type the mirror builds.
	static let valueLabel = "differentialMirrorValue"

	/// The label of the forwarding mirror's instantiator its root holds.
	static let builderLabel = "mirrorBuilder"

	/// The mirror's file: a root, or, when the mirror forwards the mock's required parameters, the mirror and a root of
	/// its own that holds an instantiator of it.
	///
	/// The mirror stores no creation stamp (`DifferentialValueCreationStamp`): no probe describes the mirror itself, so its
	/// stamp would count as an instance built and never met.
	/// - Parameter conformance: What the mirror conforms to beyond `Instantiable`, as the graph's roots and types do.
	func source(conformance: String) -> String {
		var lines = (isMainActorIsolated ? ["@MainActor"] : []) + [isForwarding ? "@Instantiable" : "@Instantiable(isRoot: true)", "public final class \(name): Instantiable\(conformance) {"]
		lines.append("\tpublic init(\(declarations.map { "\($0.property.label): \(GraphFuzzerSpelling.escapingType(of: $0.property.type))" }.joined(separator: ", "))) {")
		lines += declarations.map { "\t\tself.\($0.property.label) = \($0.property.label)" }
		if argumentBindings.isEmpty {
			lines.append("\t\t\(Self.valueLabel) = \(construction)")
		} else {
			lines.append("\t\t// Swift 6 does not let the mirror send the actor values in its initializer’s region, so each argument is a local.")
			lines.append("\t\tdo {")
			lines += argumentBindings.map { "\t\t\tnonisolated(unsafe) let \($0)" }
			lines.append("\t\t\t\(Self.valueLabel) = \(construction)")
			lines.append("\t\t}")
		}
		lines.append("\t}")
		lines.append("")
		lines += declarations.map { "\t\($0.attribute) let \($0.property.label): \($0.property.type)" }
		lines.append("\tlet \(Self.valueLabel): \(mockedTypeName)")
		lines.append("}")
		if isForwarding {
			// A `Sendable` root stores only `Sendable` wrappers.
			let builderType = "\(conformance == ", Sendable" ? "SendableInstantiator" : "Instantiator")<\(name)>"
			lines += ["", "@Instantiable(isRoot: true)", "public final class \(hostName): Instantiable\(conformance) {"]
			lines += [
				"\tpublic init(\(Self.builderLabel): \(builderType)) {",
				"\t\tself.\(Self.builderLabel) = \(Self.builderLabel)",
				"\t}",
				"",
				"\t@Instantiated let \(Self.builderLabel): \(builderType)",
				"}",
			]
		}
		return lines.joined(separator: "\n") + "\n"
	}
}

/// What the mirror model says a mocked type's generated `mock()` builds beside the mocked type, which the oracle checks
/// against the mock's `SafeDIOverrides` before it decides whether to compare the mock (R4).
struct GraphFuzzerMockRootExpectation: Equatable {
	let mockedTypeName: String
	/// The types the mock builds beside the mocked type – its own children and the promoted dependencies – each by its
	/// concrete type's name, sorted.
	let builtTypeNames: [String]
	/// How many `onlyIfAvailable` overrides the mock takes: one per dependency its tree receives only if available that
	/// nothing in the tree provides and no forwarded property fulfills, by the form the caller passes.
	let onlyIfAvailableOverrideCount: Int
}

extension GraphFuzzerMockMirrorModel {
	/// What the generated `mock()` of `mockedTypeName`, whose mock root is `mockRoot`, builds beside the mocked type.
	func expectation(of mockRoot: MockRoot, mockedTypeName: String) -> GraphFuzzerMockRootExpectation {
		GraphFuzzerMockRootExpectation(
			mockedTypeName: mockedTypeName,
			builtTypeNames: mockRoot.children.compactMap { child -> String? in
				guard case let .instantiated(_, scopeTypeName, _) = child else { return nil }
				return scopeTypeName
			}.sorted(),
			onlyIfAvailableOverrideCount: onlyIfAvailableOverrideCount(of: mockRoot, mockedTypeName: mockedTypeName),
		)
	}

	/// Whether a type in the tree of `mockRoot` instantiates a type that no declaration of the module builds, so that no
	/// production scope holds the tree.
	func instantiatesUndeclaredType(_ mockRoot: MockRoot) -> Bool {
		mockRoot.typeNamesInTree.contains { typeName in
			let generatedProperties = propertiesToGenerate(ofTypeNamed: typeName).map(\.property)
			return types[typeName]?.dependencies.contains { dependency in
				guard case .instantiated = dependency.source, !dependency.attribute.contains("onlyIfAvailable: true") else { return false }
				return !generatedProperties.contains(dependency.property)
			} == true
		}
	}

	/// Why a mock that takes a parameter no mirror forwards has none: no app can hold its tree, or the harness lacks the
	/// value.
	func skipOfUnforwardableParameter(among requiredParameters: [GraphFuzzerMirrorProperty], of mockRoot: MockRoot, mockedTypeName: String) -> GraphFuzzerMirrorSkip {
		let typeNamesTheMockHolds = [mockedTypeName] + requiredParameters.compactMap { scopeTypeName(of: $0.type) }
		return instantiatesUndeclaredType(mockRoot) || !typeNamesAnInstanceCanExistOf.isSuperset(of: typeNamesTheMockHolds) ? .treeNoAppCanHold : .requiredParameter
	}

	/// Whether an app can make what a builder of type `builderType` takes: false where that is, or holds by value, a type
	/// of which no first instance can be made.
	func canAnAppCall(builderOfType builderType: String) -> Bool {
		guard let (name, arguments) = GraphFuzzerMirrorTypes.generic(builderType), let first = arguments.first else { return true }
		let takenTypes: [String] = if GraphFuzzerMirrorTypes.isErasedInstantiator(builderType) {
			first.hasPrefix("(") ? GraphFuzzerMirrorTypes.tupleElements(of: first).map(\.type) : [first]
		} else if name.hasSuffix("Instantiator") {
			types[first]?.dependencies.filter { $0.source == .forwarded }.map(\.property.type) ?? []
		} else {
			[]
		}
		return typeNamesAnInstanceCanExistOf.isSuperset(of: takenTypes.compactMap(scopeTypeName(of:)))
	}

	/// The types of which an app can make a first instance: those that hold by value only such types. A type that holds
	/// itself by value, directly or through others, is not one; an optional, a builder and a lazy wrapper hold nothing yet.
	var typeNamesAnInstanceCanExistOf: Set<String> {
		var found = Set<String>()
		var foundAnother = true
		while foundAnother {
			foundAnother = false
			for typeName in typeOrder where !found.contains(typeName) {
				let heldTypeNames = types[typeName]?.dependencies.compactMap { scopeTypeName(of: $0.property.type) } ?? []
				if heldTypeNames.allSatisfy({ found.contains($0) }) {
					found.insert(typeName)
					foundAnother = true
				}
			}
		}
		return found
	}

	/// The mirror of the mocked type `typeName`, named `name`, or why none is compared.
	/// - Parameter cache: Shared by the mocked types of one graph in type order, as the tool shares it across mock roots.
	func mirror(ofMockedTypeNamed typeName: String, named name: String, forwarding requiredParameters: [GraphFuzzerMirrorProperty] = [], cache: inout ReceivedPropertiesCache) -> Result<GraphFuzzerMockMirror, GraphFuzzerMirrorFailure> {
		mirror(of: mockRoot(ofTypeNamed: typeName, cache: &cache), mockedTypeName: typeName, named: name, forwarding: requiredParameters)
	}

	/// The mirror of the mocked type `typeName`, whose mock root is `mockRoot`, named `name`, or why none is compared.
	/// - Parameter requiredParameters: The mock's parameters without a default value, which the mirror forwards: values
	///   the mocked type forwards, and dependencies its tree receives that the mock cannot build.
	/// - Parameter optionalValues: The values the mock is handed that its tree receives only if available and nothing
	///   provides, each by its non-optional form (`optionalValues(of:mockFile:)`), which the mirror forwards too: an app
	///   that has the value above the mocked type hands it to the same receivers.
	func mirror(of mockRoot: MockRoot, mockedTypeName typeName: String, named name: String, forwarding requiredParameters: [GraphFuzzerMirrorProperty] = [], handing optionalValues: [GraphFuzzerMirrorProperty] = []) -> Result<GraphFuzzerMockMirror, GraphFuzzerMirrorFailure> {
		guard let mockedType = types[typeName] else {
			return .failure(.modelDisagrees("The model holds no declaration of `\(typeName)`."))
		}
		// A required parameter the mirror forwards as the mock binds it: a value the mocked type forwards, or a dependency
		// its tree receives by that label, as that type or as a wrapper of it, that the mocked type does not instantiate
		// itself. The mock takes others – an instance it cannot build that the mocked type or its tree instantiates, a
		// parameter it names apart from another of its label – which no forwarded declaration stands for.
		for parameter in requiredParameters {
			let isForwardedByMockedType = mockedType.dependencies.contains { $0.source == .forwarded && $0.property == parameter }
			let isReceivedInAnyForm = mockRoot.received.contains(parameter) || Self.forwardedForm(of: parameter, mockedType: mockedType, receivedInTree: mockRoot.received) != parameter
			let isReceivedByTree = isReceivedInAnyForm && !mockedType.dependencies.contains { $0.property.label == parameter.label && $0.attribute.hasPrefix("@Instantiated") }
			guard isForwardedByMockedType || isReceivedByTree else {
				return .failure(.skipped(skipOfUnforwardableParameter(among: requiredParameters, of: mockRoot, mockedTypeName: typeName)))
			}
		}
		// A value that one type receives, as itself or as a wrapper, is no parameter an app can hand down where another type of the
		// tree instantiates it and nothing builds it.
		guard requiredParameters.isEmpty || !instantiatesUndeclaredType(mockRoot) else {
			return .failure(.skipped(.treeNoAppCanHold))
		}
		// A value the mocked type forwards that is no required parameter defaults to the hand-written mock of its type,
		// when that mock takes no required argument; the mock is handed no sample of it and no production declaration
		// builds it, so the mirror has nothing to pass.
		guard mockedType.dependencies.allSatisfy({ $0.source != .forwarded || requiredParameters.contains($0.property) }) else {
			return .failure(.skipped(.requiredParameter))
		}
		let forwardedOptionalValues = optionalValues.map { Self.forwardedForm(of: $0, mockedType: mockedType, receivedInTree: mockRoot.received) }
		let receivableOptionalValues = forwardedOptionalValues.flatMap { [$0] + [$0.lazilyInstantiatedInstanceOfDeclaredBinding].compactMap(\.self) }
		// The mirror forwards each value the mocked type forwards, so an alias of one of them is fulfilled in the mirror as
		// the mock and production bind it, to that value.
		var declaredProperties = mockedType.forwardedReceivableProperties.union(receivableOptionalValues)
		for child in mockRoot.children {
			if case .instantiated = child {
				declaredProperties.formUnion(child.receivableProperties.map(\.unwrapped))
				declaredProperties.formUnion(child.receivableProperties)
			}
		}
		func isDeclared(_ property: GraphFuzzerMirrorProperty) -> Bool {
			declaredProperties.contains(property) || (property.isOptional && declaredProperties.contains(property.unwrapped))
		}
		// The mocked type's aliases the mirror declares: those whose fulfilling property it declares, found to a fixed
		// point for an alias of another of the type's aliases.
		var declaredAliases = Set<GraphFuzzerMirrorProperty>()
		var foundAlias = true
		while foundAlias {
			foundAlias = false
			for case let .aliased(property, fulfillingProperty, _) in mockRoot.children where !declaredAliases.contains(property) && isDeclared(fulfillingProperty) {
				declaredAliases.insert(property)
				declaredProperties.insert(property)
				if let instance = property.lazilyInstantiatedInstanceOfDeclaredBinding {
					declaredProperties.insert(instance)
				}
				foundAlias = true
			}
		}
		// What the mirror's declarations put in scope, as production reads them: each child it builds by its non-optional
		// form, with the instance of a lazily instantiated one, and each alias it declares.
		var mirrorDeclaredProperties = mockedType.forwardedReceivableProperties
		for child in mockRoot.children {
			switch child {
			case let .instantiated(property, _, _):
				mirrorDeclaredProperties.formUnion([property.unwrapped] + [property.unwrapped.lazilyInstantiatedInstance].compactMap(\.self))
			case let .aliased(property, _, _) where declaredAliases.contains(property):
				mirrorDeclaredProperties.formUnion([property] + [property.lazilyInstantiatedInstanceOfDeclaredBinding].compactMap(\.self))
			case .aliased:
				break
			}
		}
		var promotedDeclaredProperties = Set(receivableOptionalValues)
		for case let .instantiated(property, _, _) in mockRoot.promotedChildren {
			promotedDeclaredProperties.formUnion([property.unwrapped] + [property.unwrapped.lazilyInstantiatedInstance].compactMap(\.self))
		}
		// The mock's required parameters, which the mirror forwards, then what the mock builds beside the mocked type. A
		// value the mock takes by value and wraps for its tree's receives of one wrapper kind (`lazily-instantiated.md`)
		// is forwarded as that wrapper, whose declaration provides its instance too, as a parent that declares the wrapper
		// gives the tree the mock's value; a value the mocked type forwards stays as it is, since a forwarded value is
		// never the source of another form of its label.
		var declarations = requiredParameters.map { parameter in
			GraphFuzzerMockMirror.Declaration(attribute: "@Forwarded", property: Self.forwardedForm(of: parameter, mockedType: mockedType, receivedInTree: mockRoot.received))
		} + forwardedOptionalValues.map { GraphFuzzerMockMirror.Declaration(attribute: "@Forwarded", property: $0) }
		for child in mockRoot.children {
			switch child {
			case let .instantiated(property, scopeTypeName, isErased):
				// A promoted optional form is built as its non-optional value. A property the mocked type fulfills by another
				// type than it declares, without erasing it to a concrete existential (`ErasedInstantiator<(), any Api>`), names
				// that type as the mocked type does.
				let namesFulfillingType = mockedType.dependencies.contains { dependency in
					guard dependency.property.label == property.label, case .instantiated(_?, false) = dependency.source else { return false }
					return true
				}
				declarations.append(GraphFuzzerMockMirror.Declaration(
					attribute: isErased ? "@Instantiated(fulfilledByType: \"\(scopeTypeName)\", erasedToConcreteExistential: true)" : namesFulfillingType ? "@Instantiated(fulfilledByType: \"\(scopeTypeName)\")" : "@Instantiated",
					property: property.unwrapped,
					builtTypeName: scopeTypeName,
				))
			case let .aliased(property, fulfillingProperty, onlyIfAvailable):
				guard declaredAliases.contains(property), let dependency = mockedType.dependencies.first(where: { $0.property == property }) else {
					// A required alias the mirror cannot declare, of a mock that takes no required parameter, is fulfilled
					// through an alias the mock creates from an override it binds, which production does not create.
					guard onlyIfAvailable else {
						return .failure(.skipped(.requiredReceiveOfUncreatedAlias))
					}
					continue
				}
				// An alias of the optional form of a property the mock promotes and builds non-optional refers to that
				// property, as the mock hands it the non-optional value it binds. The mirror, which declares the property
				// itself, names the declaration's type, since production reads a rename of a property its own type
				// declares as a rename of exactly that property. An alias of the optional form of the mocked type's own
				// property is copied as it is: production rejects it wherever a tree builds the type.
				var attribute = dependency.attribute
				var writtenFulfillingProperty = fulfillingProperty
				if fulfillingProperty.isOptional, !mirrorDeclaredProperties.contains(fulfillingProperty), promotedDeclaredProperties.contains(fulfillingProperty.unwrapped) {
					let ofType = "ofType: \(fulfillingProperty.type).self"
					guard attribute.components(separatedBy: ofType).count == 2 else {
						return .failure(.modelDisagrees("The mirror cannot find `\(ofType)` in `\(attribute)` to retype the alias `\(property)`."))
					}
					attribute = attribute.replacingOccurrences(of: ofType, with: "ofType: \(fulfillingProperty.unwrapped.type).self")
					writtenFulfillingProperty = fulfillingProperty.unwrapped
				}
				declarations.append(GraphFuzzerMockMirror.Declaration(
					attribute: attribute,
					property: property,
					alias: GraphFuzzerMockMirror.Declaration.Alias(fulfillingProperty: writtenFulfillingProperty, onlyIfAvailable: onlyIfAvailable),
				))
			}
		}
		guard Set(declarations.map(\.property.label)).count == declarations.count else {
			return .failure(.skipped(.twoFormsOfOneLabel))
		}
		switch productionResolutionSkip(of: mockRoot, declarations: declarations) {
		case let skip?:
			return .failure(.skipped(skip))
		case nil:
			break
		}
		var arguments = [String]()
		for dependency in mockedType.dependencies {
			let argument: String? = switch dependency.source {
			case .instantiated:
				// An optional instantiated property is instantiated only if available, since the macro rejects every other
				// one: where nothing the mock builds fulfills it, the mock binds `nil`, as production does.
				Self.argument(for: dependency.property, isRequired: !dependency.property.isOptional, from: declarations)
			case let .aliased(_, onlyIfAvailable):
				Self.argument(for: dependency.property, isRequired: !onlyIfAvailable, from: declarations)
			case let .received(onlyIfAvailable):
				Self.argument(for: dependency.property, isRequired: !onlyIfAvailable, from: declarations)
			case .forwarded:
				Self.argument(for: dependency.property, isRequired: true, from: declarations)
			}
			guard let argument else {
				return .failure(.modelDisagrees("The mirror declares nothing it can pass `\(typeName)` for `\(dependency.property)`, which the mock passes without a required parameter."))
			}
			arguments.append("\(dependency.property.label): \(argument)")
		}
		// An actor's initializer is handed each argument through a local of its own (`argumentBindings`).
		var argumentBindings = [String]()
		if actorTypeNames.contains(typeName) {
			for (index, dependency) in mockedType.dependencies.enumerated() {
				let local = "mirrorArgument\(index)"
				argumentBindings.append("\(local): \(dependency.property.type) = \(arguments[index].dropFirst(dependency.property.label.count + 2))")
				arguments[index] = "\(dependency.property.label): \(local)"
			}
		}
		// A mocked type's generated `mock()` calls through to its hand-written mock, passing what that mock takes, so the
		// mirror calls the same method. A method and an initializer take their arguments in an order of their own, which a graph
		// with its properties reversed keeps.
		let argumentsByLabel = Dictionary(uniqueKeysWithValues: zip(mockedType.dependencies.map(\.property.label), arguments))
		let construction: String
		if let handWrittenMock = mockedType.handWrittenMock {
			construction = "\(typeName).\(handWrittenMock.name)(\(handWrittenMock.parameterLabels.compactMap { argumentsByLabel[$0] }.joined(separator: ", ")))"
		} else if mockedType.isExtension {
			construction = "\(typeName).instantiate(\(arguments.joined(separator: ", ")))"
		} else {
			let argumentsInOrder = mockedType.initializerLabels.compactMap { argumentsByLabel[$0] }
			construction = "\(typeName)(\((argumentsInOrder.count == arguments.count ? argumentsInOrder : arguments).joined(separator: ", ")))"
		}
		return .success(GraphFuzzerMockMirror(
			mockedTypeName: typeName,
			name: name,
			declarations: declarations,
			construction: construction,
			argumentBindings: argumentBindings,
			shapes: shapes(of: mockRoot, mockedTypeName: typeName),
		))
	}

	/// The values the mock in `mockFile` takes as overrides because its tree receives them only if available and nothing
	/// provides them, each by its non-optional form, in the order of the overrides: those a mirror can forward under the
	/// field's label. Left out is a value whose label the tree also receives with another type: the mock hands a set
	/// value to each receiver of its type, while production hands each the nearest declaration of the label. A field for
	/// a dependency the tree instantiates only if available is no receive, so no value above the mocked type fulfills it.
	func optionalValues(of mockRoot: MockRoot, mockFile: String) -> [GraphFuzzerMirrorProperty] {
		GraphFuzzerMockOverrides.overrideFields(mockFile).filter(GraphFuzzerMockOverrides.isOnlyIfAvailableOverride).compactMap { field in
			let property = GraphFuzzerMirrorProperty(label: field.label, type: field.type)
			let receivedForms = Set(mockRoot.received.filter { $0.label == property.label }.map(\.validatedForDependencyCycles.unwrapped))
			return receivedForms == [property.validatedForDependencyCycles.unwrapped] ? property.unwrapped : nil
		}
	}

	/// The form in which the mirror forwards the mock's required parameter `parameter`: the one wrapper kind the tree
	/// receives it in, where the mock takes it by value and the mocked type does not forward it, else as it is.
	private static func forwardedForm(of parameter: GraphFuzzerMirrorProperty, mockedType: TypeDeclaration, receivedInTree: Set<GraphFuzzerMirrorProperty>) -> GraphFuzzerMirrorProperty {
		guard !parameter.isOptional, !mockedType.dependencies.contains(where: { $0.source == .forwarded && $0.property == parameter }) else {
			return parameter
		}
		let wrappers = Set(receivedInTree.map(\.unwrapped).filter { $0.lazilyInstantiatedInstance == parameter })
		guard wrappers.count == 1, let wrapper = wrappers.first else { return parameter }
		return wrapper
	}

	/// What the mirror passes the mocked type for `property`: the declaration of it, the instance of a lazily
	/// instantiated declaration of its by-value form, the non-optional declaration of an optional property, or `nil` for
	/// a property received only if available that the mirror does not declare. `nil` when there is nothing to pass.
	private static func argument(for property: GraphFuzzerMirrorProperty, isRequired: Bool, from declarations: [GraphFuzzerMockMirror.Declaration]) -> String? {
		let declaredArgument = [property, property.unwrapped].lazy.compactMap { candidate -> String? in
			if let declaration = declarations.first(where: { $0.property == candidate }) {
				declaration.property.label
			} else if let declaration = declarations.first(where: { $0.property.lazilyInstantiatedInstance == candidate }) {
				"\(declaration.property.label).instance"
			} else {
				nil
			}
		}.first
		return declaredArgument ?? (isRequired ? nil : "nil")
	}

	/// A property a scope of the mirror's production tree declares, and whether production creates it: an
	/// `onlyIfAvailable` alias whose fulfilling property nothing above it declares is not created.
	private struct ProductionDeclaration: Hashable {
		let property: GraphFuzzerMirrorProperty
		let isCreated: Bool
	}

	/// Why the production generator would build the mirror's tree otherwise than the mock builds the mock root's, as the
	/// Manual and CLAUDE.md state for a mock, or `nil`: each alias the mirror declares, found among the mirror's own
	/// declarations, and each receive and alias in the trees the mock root builds, found by its label in the closest scope
	/// above it that declares the label, as production resolves it, where an `onlyIfAvailable` alias is created only when
	/// its fulfilling property is declared above it. A mock binds every property its tree receives only if available, so
	/// it creates every such alias. A receive whose closest declaration of its label has another type is no reason to
	/// skip: production passes `nil` for one received only if available, as the mock's override of its own type does,
	/// and rejects a required one, as the mock does.
	private func productionResolutionSkip(of mockRoot: MockRoot, declarations: [GraphFuzzerMockMirror.Declaration]) -> GraphFuzzerMirrorSkip? {
		var rootDeclarations = [String: Set<ProductionDeclaration>]()
		for declaration in declarations {
			for property in [declaration.property] + [declaration.attribute.hasPrefix("@Instantiated") ? declaration.property.lazilyInstantiatedInstance : declaration.property.lazilyInstantiatedInstanceOfDeclaredBinding].compactMap(\.self) {
				rootDeclarations[property.label, default: []].insert(ProductionDeclaration(property: property, isCreated: true))
			}
		}
		// The mocked type's aliases the mirror does not declare, which production does not create.
		for case let .aliased(property, _, _) in mockRoot.children[..<mockRoot.ownChildCount] where !declarations.contains(where: { $0.property == property }) {
			rootDeclarations[property.label, default: []].insert(ProductionDeclaration(property: property, isCreated: false))
		}
		/// The closest declaration on `path` of the label of `property`, nearest last, and whether it provides `property`:
		/// exactly, or, for an optional property, by its non-optional form.
		func resolution(of property: GraphFuzzerMirrorProperty, in declarationsOnPath: [[String: Set<ProductionDeclaration>]]) -> (declaration: ProductionDeclaration?, isExact: Bool)? {
			guard let nearest = declarationsOnPath.last(where: { $0[property.label] != nil })?[property.label] else { return nil }
			if let exact = nearest.first(where: { $0.property == property }) {
				return (exact, true)
			} else if property.isOptional, let unwrapped = nearest.first(where: { $0.property == property.unwrapped }) {
				return (unwrapped, false)
			} else {
				return (nil, false)
			}
		}
		/// Why a receive of `receivedProperty`, required or only if available, resolves otherwise in production than in the
		/// mock, or `nil`.
		func skipReason(receiving receivedProperty: GraphFuzzerMirrorProperty, isRequired: Bool, in declarationsOnPath: [[String: Set<ProductionDeclaration>]]) -> GraphFuzzerMirrorSkip? {
			guard isRequired else { return nil }
			guard let (declaration, isExact) = resolution(of: receivedProperty, in: declarationsOnPath) else {
				// Nothing above declares it: a required receive the mock fulfills without a parameter is one of a property
				// the mock binds to an override, through an alias production does not create.
				return .requiredReceiveOfUncreatedAlias
			}
			guard let declaration else {
				// A declaration of the label with another type: production rejects the receive as hidden, as the mock does.
				return nil
			}
			if !declaration.isCreated {
				return .requiredReceiveOfUncreatedAlias
			} else if !isExact {
				// A required receive or alias of the optional form, which production does not fulfill with the
				// non-optional declaration.
				return .requiredOptionalReceiveOfNonOptionalDeclaration
			} else {
				return nil
			}
		}
		// The mirror's own aliases, the mocked type's, refer to the mirror's declarations, as a root's aliases must.
		for declaration in declarations {
			guard let alias = declaration.alias, let aliasSkip = skipReason(receiving: alias.fulfillingProperty, isRequired: !alias.onlyIfAvailable, in: [rootDeclarations]) else { continue }
			return aliasSkip
		}
		var skip: GraphFuzzerMirrorSkip?
		// The walk visits each path of the trees, so it stops after 10,000 visits rather than grow with the paths of a
		// dense graph. A corpus graph holds at most about a dozen sparsely connected types, far fewer paths than that. A
		// truncated walk would miss a reason to skip, and so show as the tool's rejection of the value-oracle fixture
		// naming the mirror, never as a silent pass.
		var visits = 0
		/// The declarations of each scope on the path, nearest last.
		func visit(_ typeName: String, path: [String], declarationsOnPath: [[String: Set<ProductionDeclaration>]]) {
			visits += 1
			guard skip == nil, visits < 10_000 else { return }
			let propertiesToGenerate = propertiesToGenerate(ofTypeNamed: typeName)
			// The scope's own declarations, its aliases created when what they refer to is: among its own declarations
			// first, then above it, found to a fixed point for a chain of aliases on one scope.
			var scopeDeclarations = [String: Set<ProductionDeclaration>]()
			for property in propertiesToDeclare(ofTypeNamed: typeName, generating: propertiesToGenerate).union(types[typeName]?.forwardedReceivableProperties ?? []) {
				scopeDeclarations[property.label, default: []].insert(ProductionDeclaration(property: property, isCreated: true))
			}
			var uncreatedAliases = Set<GraphFuzzerMirrorProperty>()
			var aliasesChanged = true
			while aliasesChanged {
				aliasesChanged = false
				for case let .aliased(property, fulfillingProperty, onlyIfAvailable) in propertiesToGenerate where onlyIfAvailable && !uncreatedAliases.contains(property) {
					let fulfilling = resolution(of: fulfillingProperty, in: declarationsOnPath + [scopeDeclarations.filter { $0.key != property.label }])
					let isCreated = fulfilling.flatMap(\.declaration).map { $0.isCreated && !uncreatedAliases.contains($0.property) } ?? false
					if !isCreated {
						uncreatedAliases.insert(property)
						aliasesChanged = true
					}
				}
			}
			for alias in uncreatedAliases {
				scopeDeclarations[alias.label]?.remove(ProductionDeclaration(property: alias, isCreated: true))
				scopeDeclarations[alias.label, default: []].insert(ProductionDeclaration(property: alias, isCreated: false))
			}
			for dependency in types[typeName]?.dependencies ?? [] where skip == nil {
				switch dependency.source {
				case let .received(onlyIfAvailable):
					skip = skipReason(receiving: dependency.property, isRequired: !onlyIfAvailable, in: declarationsOnPath)
				case let .aliased(fulfillingProperty, onlyIfAvailable):
					// An alias of a property its own scope declares refers to that property, which, as another of the scope's
					// `onlyIfAvailable` aliases, may not be created.
					if dependencies(ofTypeNamed: typeName, declare: fulfillingProperty) {
						if !onlyIfAvailable, resolution(of: fulfillingProperty, in: [scopeDeclarations])?.declaration?.isCreated == false {
							skip = .requiredReceiveOfUncreatedAlias
						}
					} else {
						skip = skipReason(receiving: fulfillingProperty, isRequired: !onlyIfAvailable, in: declarationsOnPath)
					}
				case .instantiated, .forwarded:
					continue
				}
			}
			for case let .instantiated(_, childTypeName, _) in propertiesToGenerate where !path.contains(childTypeName) {
				visit(childTypeName, path: path + [childTypeName], declarationsOnPath: declarationsOnPath + [scopeDeclarations])
			}
		}
		// The path starts below the mirror, which is not the mocked type: production builds the mocked type again where its
		// own tree instantiates it, through a builder, and resolves what that instance receives above it.
		for case let .instantiated(_, childTypeName, _) in mockRoot.children {
			visit(childTypeName, path: [childTypeName], declarationsOnPath: [rootDeclarations])
		}
		return skip
	}

	/// Whether the type `typeName` declares `property` itself – instantiates, forwards, or aliases it – or its
	/// non-optional form.
	private func dependencies(ofTypeNamed typeName: String, declare property: GraphFuzzerMirrorProperty) -> Bool {
		(types[typeName]?.dependencies ?? []).contains { dependency in
			switch dependency.source {
			case .instantiated, .forwarded, .aliased:
				dependency.receivableProperties.contains(property) || dependency.receivableProperties.contains(property.unwrapped)
			case .received:
				false
			}
		}
	}

	/// The `onlyIfAvailable` overrides the mock takes, as `mockRootParameters` classifies the received properties: by
	/// value, each that nothing the mock root declares provides and that every receiver receives only if available.
	private func onlyIfAvailableOverrideCount(of mockRoot: MockRoot, mockedTypeName: String) -> Int {
		let declaredProperties = propertiesToDeclare(ofTypeNamed: mockedTypeName, generating: mockRoot.children)
		// A property the mocked type forwards is a parameter of `mock()`, which fulfills a receive of it or of its optional
		// form anywhere in the tree.
		let forwardedProperties = types[mockedTypeName]?.forwardedReceivableProperties ?? []
		func isFulfilledByForwardedProperty(_ property: GraphFuzzerMirrorProperty) -> Bool {
			forwardedProperties.contains(property) || forwardedProperties.contains(property.unwrapped)
		}
		/// As `isProvidedByTree`: the tree declares the property, or the optional form's non-optional form, or, for a
		/// non-optional property, a node of its optional form, which a mock builds non-optional.
		func isProvidedByTree(_ property: GraphFuzzerMirrorProperty) -> Bool {
			declaredProperties.contains(property)
				|| (property.isOptional && declaredProperties.contains(property.unwrapped))
				|| (!property.isOptional && declaredProperties.contains(GraphFuzzerMirrorProperty(label: property.label, type: property.type + "?")))
		}
		// The mocked type's instantiated dependencies no scope builds, which `mock()` takes. The instance of such a wrapper
		// provides only that wrapper, so a receive of the other wrapper kind takes the instance as a parameter or an
		// override (`isProvidedByTreeByValue`).
		let uncoveredProperties = Set((types[mockedTypeName]?.dependencies ?? []).compactMap { dependency -> GraphFuzzerMirrorProperty? in
			guard case .instantiated = dependency.source,
			      !mockRoot.children.contains(where: { $0.property == dependency.property || $0.lazilyInstantiatedInstance == dependency.property })
			else { return nil }
			return dependency.property
		})
		let uncoveredWrapperInstances = Set(uncoveredProperties.compactMap(\.lazilyInstantiatedInstance))
		func isProvidedByTreeByValue(_ property: GraphFuzzerMirrorProperty) -> Bool {
			isProvidedByTree(property) && !uncoveredWrapperInstances.contains(property.unwrapped)
		}
		// As `mockRootParameters`: the lazily instantiated dependencies the tree receives and the mock cannot build are
		// classified by their instances, and so then is every received property. The generator also keeps the instance of
		// a received wrapper beside a forwarded property of its label (`isBesideForwardedProperty`), which this count
		// drops with every property a forwarded one fulfills: no corpus graph forwards a property whose label its tree
		// receives as a wrapper, and such a mock takes a required parameter, so a divergence would show only as
		// `mirrorModelDisagreesWithMock`. Port the term when the fuzzer draws that shape.
		let lazilyInstantiatedReceivedProperties = mockRoot.received.filter { property in
			GraphFuzzerMirrorTypes.lazilyInstantiatedInstanceType(of: property.unwrapped.type) != nil
				&& !isProvidedByTree(property)
				&& (!isProvidedByTreeByValue(property.validatedForDependencyCycles) || uncoveredProperties.contains(property.validatedForDependencyCycles.unwrapped))
				&& !isFulfilledByForwardedProperty(property)
		}
		// A property every receive of which production always passes `nil` has no override.
		let received = mockRoot.received.subtracting(propertiesEveryReceiveOfWhichIsPassedNil(of: mockRoot, mockedTypeName: mockedTypeName))
		let receivedParameterProperties = lazilyInstantiatedReceivedProperties.isEmpty
			? received
			: Set(received.filter { !isFulfilledByForwardedProperty($0) }.map(\.validatedForDependencyCycles))
		// As `mockRootParameters`, which classifies by value only where some lazily instantiated dependency is: otherwise a
		// receive only if available of a wrapper whose instance the tree provides through a wrapper of the other kind, which
		// cannot be made from it, keeps its override beside a requirement of that instance.
		func classified(_ property: GraphFuzzerMirrorProperty) -> GraphFuzzerMirrorProperty {
			lazilyInstantiatedReceivedProperties.isEmpty ? property : property.validatedForDependencyCycles
		}
		let requiredUnwrappedProperties = Set(mockRoot.required.filter { !isFulfilledByForwardedProperty($0) }.map { classified($0).unwrapped })
		var overrideCount = 0
		for property in receivedParameterProperties
			where !forwardedProperties.contains(property)
			&& (!property.isOptional || (!receivedParameterProperties.contains(property.unwrapped) && !forwardedProperties.contains(property.unwrapped)))
			&& !isProvidedByTreeByValue(property)
			&& !requiredUnwrappedProperties.contains(classified(property).unwrapped)
		{
			overrideCount += 1
		}
		// As `mockRootParameters`: an override too for each property a type of the tree instantiates only if available that
		// nothing fulfills, outside every `@Sendable` builder function, but one of the label and type of a value `mock()`
		// already takes. An optional instantiated property is instantiated only if available, since the macro rejects every
		// other one.
		var unavailableProperties = Set<GraphFuzzerMirrorProperty>()
		var visitedTypes = Set<String>()
		var typesToVisit = [(typeName: mockedTypeName, children: mockRoot.children, isInsideSendableFunction: false)]
		while let visit = typesToVisit.popLast() {
			guard visitedTypes.insert("\(visit.typeName) \(visit.isInsideSendableFunction)").inserted else { continue }
			if !visit.isInsideSendableFunction {
				let builtProperties = propertiesToGenerate(ofTypeNamed: visit.typeName).map(\.property)
				for dependency in types[visit.typeName]?.dependencies ?? [] {
					guard case .instantiated = dependency.source, dependency.property.isOptional, !builtProperties.contains(dependency.property) else { continue }
					unavailableProperties.insert(dependency.property)
				}
			}
			for case let .instantiated(property, scopeTypeName, _) in visit.children {
				typesToVisit.append((
					typeName: scopeTypeName,
					children: propertiesToGenerate(ofTypeNamed: scopeTypeName),
					isInsideSendableFunction: visit.isInsideSendableFunction || property.unwrapped.type.hasPrefix("Sendable"),
				))
			}
		}
		for property in unavailableProperties
			where !receivedParameterProperties.contains(property)
			&& !receivedParameterProperties.contains(property.unwrapped)
			&& !isFulfilledByForwardedProperty(property)
		{
			overrideCount += 1
		}
		return overrideCount
	}

	/// The properties received only if available in the mock's trees that production passes `nil` wherever it builds
	/// them, as the Manual's "Dependencies received only if available" states: in the mocked type's own tree, and in each
	/// promoted dependency's tree, every receive of a label back to a type that declares it reads one declaration, so a
	/// required receive there – above the receive only if available, on its type, or below it – pins that declaration to
	/// a form, and a receive only if available that reads no form one declaration provides together with it gets `nil`.
	/// A property is listed when its every receive there is pinned, each receive judged in its place, as the mock judges
	/// it: a property some place reads keeps its override.
	private func propertiesEveryReceiveOfWhichIsPassedNil(of mockRoot: MockRoot, mockedTypeName: String) -> Set<GraphFuzzerMirrorProperty> {
		/// A receive of a dependency of a type, from above it.
		struct Receive {
			let property: GraphFuzzerMirrorProperty
			let isRequired: Bool
			/// The declared forms the receive reads: a receive of `x: X?` reads `x: X` too, and an alias only if available of
			/// `x: X` reads `x: X?`.
			let reads: Set<GraphFuzzerMirrorProperty>
		}
		func declaredLabels(ofTypeNamed typeName: String) -> Set<String> {
			Set((types[typeName]?.dependencies ?? []).compactMap { dependency -> String? in
				switch dependency.source {
				case .instantiated, .forwarded:
					dependency.property.label
				case .received, .aliased:
					nil
				}
			})
		}
		func receives(ofTypeNamed typeName: String) -> [Receive] {
			let declared = declaredLabels(ofTypeNamed: typeName)
			return (types[typeName]?.dependencies ?? []).compactMap { dependency -> Receive? in
				switch dependency.source {
				case let .received(onlyIfAvailable):
					return Receive(property: dependency.property, isRequired: !onlyIfAvailable, reads: [dependency.property, dependency.property.unwrapped])
				case let .aliased(fulfillingProperty, onlyIfAvailable):
					// An alias of a label its own type declares renames that declaration, unless it keeps the label.
					guard fulfillingProperty.label == dependency.property.label || !declared.contains(fulfillingProperty.label) else { return nil }
					let otherForm = fulfillingProperty.isOptional
						? fulfillingProperty.unwrapped
						: GraphFuzzerMirrorProperty(label: fulfillingProperty.label, type: fulfillingProperty.type + "?")
					return Receive(property: fulfillingProperty, isRequired: !onlyIfAvailable, reads: onlyIfAvailable ? [fulfillingProperty, otherForm] : [fulfillingProperty, fulfillingProperty.unwrapped])
				case .instantiated, .forwarded:
					return nil
				}
			}
		}
		/// Whether one declaration can fulfill both: one either reads, or a lazily instantiated one whose instance it reads.
		func oneDeclarationFulfills(_ reads: Set<GraphFuzzerMirrorProperty>, _ otherReads: Set<GraphFuzzerMirrorProperty>) -> Bool {
			func fulfills(_ declaration: GraphFuzzerMirrorProperty, _ reads: Set<GraphFuzzerMirrorProperty>) -> Bool {
				reads.contains(declaration) || declaration.lazilyInstantiatedInstance.map(reads.contains) ?? false
			}
			return reads.union(otherReads).contains { fulfills($0, reads) && fulfills($0, otherReads) }
		}
		func childTypeNames(ofTypeNamed typeName: String) -> [String] {
			propertiesToGenerate(ofTypeNamed: typeName).compactMap { propertyToGenerate in
				guard case let .instantiated(_, childTypeName, _) = propertyToGenerate else { return nil }
				return childTypeName
			}
		}
		/// The forms the required receives of `label` below `typeName` read, back to a type that declares the label.
		func requiredReadsBelow(_ typeName: String, of label: String) -> [Set<GraphFuzzerMirrorProperty>] {
			var reads = [Set<GraphFuzzerMirrorProperty>]()
			var visited: Set<String> = [typeName]
			var typeNamesToVisit = [typeName]
			while let typeNameToVisit = typeNamesToVisit.popLast() {
				for childTypeName in childTypeNames(ofTypeNamed: typeNameToVisit) where visited.insert(childTypeName).inserted {
					reads += receives(ofTypeNamed: childTypeName).filter { $0.isRequired && $0.property.label == label }.map(\.reads)
					if !declaredLabels(ofTypeNamed: childTypeName).contains(label) {
						typeNamesToVisit.append(childTypeName)
					}
				}
			}
			return reads
		}
		struct Visit: Hashable {
			let typeName: String
			let requiredReadsAbove: [String: Set<Set<GraphFuzzerMirrorProperty>>]
			let declaredAbove: Set<String>
		}
		var pinned = Set<GraphFuzzerMirrorProperty>()
		// The properties some visit finds unpinned, which the mock offers an override for the places that read them.
		var read = Set<GraphFuzzerMirrorProperty>()
		let treeTypeNames = [mockedTypeName] + mockRoot.promotedChildren.compactMap { child -> String? in
			guard case let .instantiated(_, scopeTypeName, _) = child else { return nil }
			return scopeTypeName
		}
		var visits = Set<Visit>()
		var visitsToMake = treeTypeNames.map { Visit(typeName: $0, requiredReadsAbove: [:], declaredAbove: []) }
		while let visit = visitsToMake.popLast() {
			guard visits.insert(visit).inserted else { continue }
			let typeReceives = receives(ofTypeNamed: visit.typeName).filter { !visit.declaredAbove.contains($0.property.label) }
			for receive in typeReceives where !receive.isRequired {
				let label = receive.property.label
				let pinningReads = Array(visit.requiredReadsAbove[label] ?? [])
					+ typeReceives.filter { $0.isRequired && $0.property.label == label }.map(\.reads)
					+ requiredReadsBelow(visit.typeName, of: label)
				if pinningReads.contains(where: { !oneDeclarationFulfills(receive.reads, $0) }) {
					pinned.insert(receive.property)
				} else {
					read.insert(receive.property)
				}
			}
			var requiredReadsAbove = visit.requiredReadsAbove
			for receive in typeReceives where receive.isRequired {
				requiredReadsAbove[receive.property.label, default: []].insert(receive.reads)
			}
			let declared = declaredLabels(ofTypeNamed: visit.typeName)
			for label in declared {
				requiredReadsAbove[label] = nil
			}
			for childTypeName in childTypeNames(ofTypeNamed: visit.typeName) {
				visitsToMake.append(Visit(typeName: childTypeName, requiredReadsAbove: requiredReadsAbove, declaredAbove: visit.declaredAbove.union(declared)))
			}
		}
		return pinned.subtracting(read)
	}

	/// The shapes the mock root shows.
	private func shapes(of mockRoot: MockRoot, mockedTypeName: String) -> Set<GraphFuzzerValueOracleShape> {
		var shapes = Set<GraphFuzzerValueOracleShape>()
		let promotedProperties = mockRoot.promotedChildren.map(\.property)
		let promotedReceivable = Set(mockRoot.promotedChildren.flatMap(\.receivableProperties).map(\.unwrapped))
		var receiverCountByPromotedProperty = [GraphFuzzerMirrorProperty: Set<String>]()
		for typeName in mockRoot.typeNamesInTree {
			for dependency in types[typeName]?.dependencies ?? [] {
				switch dependency.source {
				case .received:
					if let promoted = mockRoot.promotedChildren.first(where: { $0.receivableProperties.map(\.unwrapped).contains(dependency.property.unwrapped) }) {
						receiverCountByPromotedProperty[promoted.property, default: []].insert(typeName)
						if typeName == mockedTypeName, promoted.property.lazilyInstantiatedInstance == dependency.property.unwrapped {
							shapes.insert(.instanceOfPromotedWrapperPassedToMockedType)
						}
					} else if dependency.source == .received(onlyIfAvailable: true), typeName != mockedTypeName,
					          // The tree's received properties, from which each scope subtracts what it declares: a receive the
					          // mocked type's own child or a scope above the receiver provides is not among them.
					          mockRoot.received.contains(dependency.property) || mockRoot.received.contains(dependency.property.unwrapped)
					{
						shapes.insert(.onlyIfAvailableReceiveInMockedTypesTreeLeftUnbuilt)
					}
				case let .aliased(fulfillingProperty, onlyIfAvailable):
					if promotedReceivable.contains(fulfillingProperty.unwrapped) {
						shapes.insert(onlyIfAvailable ? .onlyIfAvailableAliasOfPromotedDependency : .requiredAliasOfPromotedDependency)
					}
				case .instantiated, .forwarded:
					break
				}
			}
		}
		if receiverCountByPromotedProperty.values.contains(where: { $0.count >= 2 }) {
			shapes.insert(.promotedDependencyReceivedByTwoOrMoreTypes)
		}
		for property in promotedProperties where property.lazilyInstantiatedInstance != nil {
			let otherForms = mockRoot.received.filter { $0.label == property.label && $0 != property }
			if !otherForms.isEmpty {
				shapes.insert(.promotedWrapperReceivedInAnotherForm)
			}
		}
		for case let .instantiated(property, _, _) in mockRoot.children[..<mockRoot.ownChildCount]
			where !(types[mockedTypeName]?.dependencies.contains { $0.property == property } ?? true)
		{
			shapes.insert(.ownPropertyRebuiltAsWrapper)
		}
		return shapes
	}
}

/// Why the value oracle compares no mirror for a mocked type: a stated skip, or a model that disagrees with the mock,
/// which is a failure.
enum GraphFuzzerMirrorFailure: Error, Equatable {
	case skipped(GraphFuzzerMirrorSkip)
	case modelDisagrees(String)
}

// MARK: - The value-oracle fixture

/// What the base corpus's value oracle compares for one accepted graph: each root's generated `mock()` with the root's
/// production build (`Root.mock()` against `Root()`), and each mocked type's parameterless `mock()` with its mirror's
/// production build, both of which the value-oracle fixture holds side by side. The fixture is the graph with
/// `generateMock: true` on every root and one mirror root per compared mocked type, each in a file of its own; it only
/// feeds the oracle, so the corpus, its hashes and its pins are the graph's.
struct GraphFuzzerValueOraclePlan {
	/// Plans the comparison of `fixture`, a base corpus graph the tool accepted, from the files the tool generated for it.
	/// - Parameter storingFixture: The same graph storing every parameter, which the comparator compiles, or `nil` for
	///   the corpus graph of `fixture`’s seed drawn so, or `fixture` itself for a graph of another draw
	///   (`GraphFuzzerGenerator.storingFixture(of:)`).
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	init(fixture: GraphFuzzerFixture, generatedFiles: [String: String], storingFixture: GraphFuzzerFixture? = nil) {
		let model = GraphFuzzerMockMirrorModel(fixture: fixture)
		self.fixture = fixture
		self.storingFixture = storingFixture ?? GraphFuzzerGenerator.storingFixture(of: fixture)
		rootTypeNames = model.typeOrder.filter { model.types[$0]?.isRoot == true }
		actorTypeNames = model.actorTypeNames
		creationOrderScope = DifferentialValueCreationOrderScope(labelsNotBuiltByTypeName: model.types.mapValues { type in
			Set(type.dependencies.filter { dependency in
				switch dependency.source {
				case .received, .aliased:
					true
				case .instantiated, .forwarded:
					false
				}
			}.map(\.property.label))
		})
		lazyInstanceTypeNamesReadInBuilderCycles = model.lazyInstanceTypeNamesReadInBuilderCycles
		let mockFileSuffix = "+SafeDIMock.swift"
		var mirrors = [GraphFuzzerMockMirror]()
		var skips = [(typeName: String, skip: GraphFuzzerMirrorSkip)]()
		var modelFailures = [String]()
		var cache = GraphFuzzerMockMirrorModel.ReceivedPropertiesCache()
		// The comparator compiles the storing fixture, whose initializers are the ones a sample calls (base corpus seed 4023).
		let samples = GraphFuzzerSampleValues(fixture: self.storingFixture, model: model)
		// The tool creates mock roots in type order, sharing what it collects of each scope's received properties.
		// The types of the draw of a main-actor builder (`addingMainActorBuilderPassedFromPreview`), whose trees only the
		// main actor builds, come last, so that they move no other mirror's name or override.
		let mainActorTypeNames = Set(["MainLibrary", "MainShelf", "MainScreen"].map { fixture.typeNamePrefix + $0 })
		let typeNames = model.typeOrder.sorted()
		for typeName in typeNames.filter({ !mainActorTypeNames.contains($0) }) + typeNames.filter(mainActorTypeNames.contains) where model.types[typeName]?.generatesMock == true && model.types[typeName]?.isRoot == false {
			guard let mockFile = generatedFiles[typeName + mockFileSuffix] else {
				modelFailures.append("The tool generated no `\(typeName)\(mockFileSuffix)` for `\(typeName)`, which generates a mock.")
				continue
			}
			// The model's mock root is checked against the mock before any skip is decided, since every skip reads it (R4).
			let mockRoot = model.mockRoot(ofTypeNamed: typeName, cache: &cache)
			if let disagreement = GraphFuzzerMockOverrides.disagreement(between: model.expectation(of: mockRoot, mockedTypeName: typeName), andMockFile: mockFile, typeNamePrefix: fixture.typeNamePrefix) {
				modelFailures.append(disagreement)
				continue
			}
			// The mock's required parameters are handed sample values, which the mirror forwards.
			let requiredParameters = mockRoot.spelledAsReceived(GraphFuzzerMockOverrides.requiredParameters(mockFile))
			let mockArguments = requiredParameters.map { parameter in samples.expression(ofType: parameter.type).map { "\(parameter.label): \($0)" } }
			guard mockArguments.allSatisfy({ $0 != nil }) else {
				skips.append((typeName, model.skipOfUnforwardableParameter(among: requiredParameters, of: mockRoot, mockedTypeName: typeName)))
				continue
			}
			switch model.mirror(of: mockRoot, mockedTypeName: typeName, named: "\(fixture.typeNamePrefix)ZMirror\(mirrors.count)", forwarding: requiredParameters) {
			case var .success(mirror):
				mirror.mockArguments = mockArguments.compactMap(\.self)
				mirror.isMainActorIsolated = mainActorTypeNames.contains(typeName)
				// A wrapper the mirror forwards in place of a value the mock takes wraps a sample built up front, as the mock
				// builds the value it is handed before its wrapper reads it.
				let forwardedProperties = mirror.declarations.filter { $0.attribute == "@Forwarded" }.map(\.property)
				let wrappersOfValuesTheMockTakes = Set(forwardedProperties.filter { !requiredParameters.contains($0) })
				mirror.forwardedPropertiesSample = forwardedProperties.isEmpty ? nil : samples.forwardedPropertiesExpression(of: forwardedProperties, wrappersBuiltAroundInstances: wrappersOfValuesTheMockTakes)
				mirrors.append(mirror)
			case let .failure(.skipped(skip)):
				skips.append((typeName, skip))
			case let .failure(.modelDisagrees(reason)):
				modelFailures.append("`\(typeName).mock()`: \(reason)")
			}
		}
		self.mirrors = mirrors
		// A second mirror per mocked type whose mock takes values its tree receives only if available: the mock is handed a
		// sample of each, and the mirror forwards the same samples.
		mirrorsHandingOptionalValues = mirrors.compactMap { mirrorWithoutOverrides -> GraphFuzzerMockMirror? in
			let typeName = mirrorWithoutOverrides.mockedTypeName
			guard let mockFile = generatedFiles[typeName + mockFileSuffix] else { return nil }
			let mockRoot = model.mockRoot(ofTypeNamed: typeName, cache: &cache)
			let optionalValues = model.optionalValues(of: mockRoot, mockFile: mockFile).compactMap { property in
				samples.expression(ofType: property.type).map { (property: property, sample: $0) }
			}
			let requiredParameters = mockRoot.spelledAsReceived(GraphFuzzerMockOverrides.requiredParameters(mockFile))
			guard !optionalValues.isEmpty,
			      case var .success(mirror) = model.mirror(of: mockRoot, mockedTypeName: typeName, named: mirrorWithoutOverrides.name + "HandingOptionalValues", forwarding: requiredParameters, handing: optionalValues.map(\.property))
			else { return nil }
			mirror.mockArguments = mirrorWithoutOverrides.mockArguments
			mirror.optionalValueArguments = optionalValues.map { "\($0.property.label): \($0.sample)" }
			let forwardedProperties = mirror.declarations.filter { $0.attribute == "@Forwarded" }.map(\.property)
			mirror.forwardedPropertiesSample = samples.forwardedPropertiesExpression(of: forwardedProperties, wrappersBuiltAroundInstances: Set(forwardedProperties).subtracting(requiredParameters + optionalValues.map(\.property)))
			return mirror
		}
		forwardedPropertiesSamples = samples.forwardedPropertiesSamples
		self.skips = skips
		self.modelFailures = modelFailures
		drawnMockFiles = generatedFiles.filter { $0.key.hasSuffix(mockFileSuffix) }
		rootShapes = Self.rootShapes(of: model, rootTypeNames: rootTypeNames)
		mirrorNamesSortingBeforeTypeNames = Self.typeNamesSortingAfterMirrors(in: fixture, mirrors: mirrors)
		var everyDepthOverrideCandidatesByTypeName = [String: [GraphFuzzerOverrideCandidate]]()
		for typeName in model.typeOrder {
			everyDepthOverrideCandidatesByTypeName[typeName] = model.propertiesToGenerate(ofTypeNamed: typeName).compactMap { propertyToGenerate in
				guard case let .instantiated(property, scopeTypeName, isErased) = propertyToGenerate,
				      !isErased,
				      !property.isOptional
				else { return nil }
				switch GraphFuzzerMirrorTypes.kindOrder(of: property.type) {
				case 0:
					return GraphFuzzerOverrideCandidate(label: property.label, builtTypeName: scopeTypeName, propertyTypeName: GraphFuzzerMockMirrorModel.unqualifiedName(of: property.type))
				case 1, 3:
					// Both expressions call the instantiator themselves: with no argument where the type forwards nothing, else
					// each with a fresh sample of what it forwards, as the describer calls it.
					guard let builtType = GraphFuzzerMirrorTypes.generic(property.type)?.arguments.first, let type = model.types[scopeTypeName] else { return nil }
					var instantiateArgument = ""
					if type.dependencies.contains(where: { $0.source == .forwarded }) {
						guard let sample = samples.forwardedPropertiesSamples.first(where: { $0.type == "\(scopeTypeName).ForwardedProperties" }) else { return nil }
						instantiateArgument = sample.expression
					}
					return GraphFuzzerOverrideCandidate(label: property.label, builtTypeName: scopeTypeName, propertyTypeName: GraphFuzzerMockMirrorModel.unqualifiedName(of: builtType), isBuiltByInstantiator: true, instantiateArgument: instantiateArgument)
				default:
					return nil
				}
			}
		}
		self.everyDepthOverrideCandidatesByTypeName = everyDepthOverrideCandidatesByTypeName
		// The types a walk from the type's own dependencies, of every kind, reaches the type again from.
		var builtTypeNamesByTypeName = [String: [String]]()
		for typeName in model.typeOrder {
			builtTypeNamesByTypeName[typeName] = model.propertiesToGenerate(ofTypeNamed: typeName).compactMap { propertyToGenerate in
				switch propertyToGenerate {
				case let .instantiated(_, scopeTypeName, _):
					scopeTypeName
				case .aliased:
					nil
				}
			}
		}
		typeNamesBuiltAgainBeneathThemselves = Set(model.typeOrder.filter { typeName in
			var reached = Set<String>()
			var pending = builtTypeNamesByTypeName[typeName] ?? []
			while let next = pending.popLast() {
				guard reached.insert(next).inserted else { continue }
				pending += builtTypeNamesByTypeName[next] ?? []
			}
			return reached.contains(typeName)
		})
		overrideCandidatesByTypeName = everyDepthOverrideCandidatesByTypeName.mapValues { $0.filter { !$0.isBuiltByInstantiator } }
		var instantiateParametersByExtensionTypeName = [String: [String]]()
		for typeName in model.typeOrder {
			guard let type = model.types[typeName], type.isExtension else { continue }
			instantiateParametersByExtensionTypeName[typeName] = type.instantiateParameters
		}
		self.instantiateParametersByExtensionTypeName = instantiateParametersByExtensionTypeName
		// The hand-written mock of each type that returns one of the type's additional types, matched by its name and the
		// type it returns, as the model matches a mock that returns the type itself; none where two types' mocks match.
		let handWrittenMocks = GraphFuzzerMockMirrorModel.handWrittenMocks(in: fixture)
		var handWrittenMocksReturningAdditionalTypes = [String: GraphFuzzerMockMirrorModel.HandWrittenMock]()
		for typeName in model.typeOrder {
			guard let type = model.types[typeName] else { continue }
			let mockName = type.customMockName ?? "mock"
			let matches = handWrittenMocks.filter { mock in
				mock.name == mockName && type.additionalTypes.contains { GraphFuzzerMockMirrorModel.unqualifiedName(of: $0) == mock.returnTypeName }
			}
			let claimedByAnotherType = model.typeOrder.contains { otherTypeName in
				otherTypeName != typeName && matches.contains { mock in
					model.types[otherTypeName]?.additionalTypes.contains { GraphFuzzerMockMirrorModel.unqualifiedName(of: $0) == mock.returnTypeName } == true
				}
			}
			if matches.count == 1, !claimedByAnotherType {
				handWrittenMocksReturningAdditionalTypes[typeName] = matches[0]
			}
		}
		self.handWrittenMocksReturningAdditionalTypes = handWrittenMocksReturningAdditionalTypes
		let pinnedScreenName = "\(fixture.typeNamePrefix)PinScreen"
		pinnedPlacePair = fixture.swiftFileContent.contains { content in GraphFuzzerSourceLine.lines(of: content).contains { $0.declaredTypeName == pinnedScreenName } }
			? DifferentialValueProbePair(
				name: "\(pinnedScreenName).mock() against production",
				featureExpression: "\(pinnedScreenName).mock()",
				knownRightExpression: "\(fixture.typeNamePrefix)\(Self.pinnedPlaceRootName)().pinHost.pinMiddle.pinScreen",
			)
			: nil
		nestedCycleShape = NestedCycleShape(of: fixture)
	}

	let fixture: GraphFuzzerFixture
	/// The same graph storing every parameter, with a creation stamp in every class when the generator drew it.
	let storingFixture: GraphFuzzerFixture
	/// The graph's roots, in declaration order.
	let rootTypeNames: [String]
	/// The graph's `actor` types, which no override sentinel builds.
	let actorTypeNames: Set<String>
	/// The mock files the tool generated for the graph as drawn, by name, which the value-oracle run must generate alike
	/// (R6).
	let drawnMockFiles: [String: String]
	/// The mirror of each compared mocked type, in type order.
	let mirrors: [GraphFuzzerMockMirror]
	/// A second mirror of each compared mock that takes values its tree receives only if available and nothing provides:
	/// the pair hands the mock a sample of every one, and the mirror, which forwards the same samples, shows which
	/// receivers production hands them to. An override the mock loses on the way to a receiver differs there.
	let mirrorsHandingOptionalValues: [GraphFuzzerMockMirror]
	/// The sample value of each type's `ForwardedProperties` that has one, which the describer calls an instantiator of
	/// the type with.
	let forwardedPropertiesSamples: [DifferentialValueSample]
	/// Each mocked type of the graph the oracle compares no mirror for, and why.
	let skips: [(typeName: String, skip: GraphFuzzerMirrorSkip)]
	/// Where the mirror model disagrees with a generated mock (`mirrorModelDisagreesWithMock`): a model left behind by a
	/// change to what a mock promotes, or a mock that promotes another set than the rules state.
	let modelFailures: [String]
	/// The shapes each root's production tree shows, by root.
	let rootShapes: [String: Set<GraphFuzzerValueOracleShape>]
	/// The type names of the graph that sort after a mirror's name, which would let a mirror change the order of the
	/// tool's alphabetical walks: always empty, by the mirrors' names.
	let mirrorNamesSortingBeforeTypeNames: [String]
	/// The dependencies of each type of the graph whose override the override oracle may pass a mock that builds the type
	/// at its root or configures it, in declaration order.
	let overrideCandidatesByTypeName: [String: [GraphFuzzerOverrideCandidate]]
	/// Those, and each type's instantiators of a type that forwards nothing, which the every-depth override oracle calls.
	let everyDepthOverrideCandidatesByTypeName: [String: [GraphFuzzerOverrideCandidate]]
	/// The types of the graph that are built again beneath themselves, through dependencies of any kind: a lazy cycle
	/// closes on one builder function, so a mock reads one override of such a type, and of what it builds, on every lap.
	let typeNamesBuiltAgainBeneathThemselves: Set<String>
	/// The parameters of each of the graph's extensions' `instantiate(…)`, each as declared, by the type it builds.
	let instantiateParametersByExtensionTypeName: [String: [String]]
	/// The hand-written mock of each type of the graph that returns one of the type's additional types, by the type: a
	/// property of the type the mock returns is built with it (`mockReturnTypeIsCompatible`), so the builder of its
	/// configuration takes the mock's parameters.
	let handWrittenMocksReturningAdditionalTypes: [String: GraphFuzzerMockMirrorModel.HandWrittenMock]
	/// In a graph that draws a type built twice with differing pins (`addingTypeBuiltTwiceWithDifferingPins`), `PinScreen`'s
	/// mock against the `PinScreen` production builds in `PinHost`'s tree, which `ZPinRoot`, a root only the value-oracle
	/// fixture declares, instantiates: the mock binds two forms of `pinToken`, which no mirror declares
	/// (`GraphFuzzerMirrorSkip.twoFormsOfOneLabel`), and must pass `nil` to the one `PinLeaf` a required receive pins, as
	/// production does, and the other the `PinToken` it builds. `nil` in every other graph.
	let pinnedPlacePair: DifferentialValueProbePair?
	/// The instances whose creation order the value graph judges: what each mocked type's own subtree builds
	/// (`DifferentialValueCreationOrderScope`), the received and renamed properties of each of the graph's types left out.
	let creationOrderScope: DifferentialValueCreationOrderScope
	/// The instance types of the `LazilyInstantiated` properties that a type in a cycle of builders receives, as the wrapper
	/// or as its instance, whose instances the comparison of the records' mocks with the tree's leaves out of the creation
	/// order (`DifferentialValueCreationOrderScope.typeNamesLeftOut`, numbered difference 49).
	let lazyInstanceTypeNamesReadInBuilderCycles: Set<String>

	/// In a graph that draws a type built again through a second lazy cycle (`addingTypeBuiltAgainThroughSecondLazyCycle`),
	/// what the draw drew of `NestRoot`'s tree, read from the graph's source. `nil` in every other graph.
	let nestedCycleShape: NestedCycleShape?

	/// `NestRoot`'s production build against the same tree built by hand to the Manual's rule, a `@Received` property
	/// takes the nearest declaration above it, by `ZNestMirror.build()`, which only the value-oracle fixture declares:
	/// a mock of `NestRoot` and its production build pass a label through the functions lazy cycles close on by one rule,
	/// so the root's own pair cannot tell a wrong rule from a right one. `nil` in every graph without the draw.
	var nestedCyclePair: DifferentialValueProbePair? {
		guard nestedCycleShape != nil else { return nil }
		return DifferentialValueProbePair(
			name: "\(fixture.typeNamePrefix)NestRoot() against a tree built by hand",
			featureExpression: "\(fixture.typeNamePrefix)NestRoot()",
			knownRightExpression: "\(fixture.typeNamePrefix)\(Self.nestedCycleMirrorName).build()",
		)
	}

	/// The name, after the graph's prefix, of the type whose `build()` builds `NestRoot`'s tree by hand in the
	/// value-oracle fixture of a graph with a `nestedCyclePair`. It sorts after every type name of the graph, as a
	/// mirror's does.
	static let nestedCycleMirrorName = "ZNestMirror"

	/// What `addingTypeBuiltAgainThroughSecondLazyCycle` drew, read from a graph's source.
	struct NestedCycleShape: Equatable {
		/// `nil` for a graph without `NestRoot`.
		init?(of fixture: GraphFuzzerFixture) {
			let prefix = fixture.typeNamePrefix
			var propertiesByTypeName = [String: [(label: String, type: String)]]()
			var currentTypeName = ""
			for line in fixture.swiftFileContent.flatMap(GraphFuzzerSourceLine.lines(of:)) {
				switch line {
				case let .typeDeclaration(name):
					currentTypeName = name
				case let .property(_, label, type):
					propertiesByTypeName[currentTypeName, default: []].append((label, type))
				case .instantiableAttribute, .instantiateMethod, .other:
					break
				}
			}
			guard let rootProperties = propertiesByTypeName["\(prefix)NestRoot"],
			      let innerProperties = propertiesByTypeName["\(prefix)NestInner"]
			else { return nil }
			closesFirstCycleFirst = innerProperties.first?.label == "nestOuterBuilder"
			hasThirdCycle = propertiesByTypeName["\(prefix)NestThird"] != nil
			receivesOnlyIfAvailable = !rootProperties.contains { $0.label == "nestLabel" }
			isSendable = rootProperties.contains { $0.type.hasPrefix("SendableInstantiator<") }
			func lazyWrapper(ofLabelOn properties: [(label: String, type: String)]?) -> String? {
				guard let type = properties?.first(where: { $0.label == "nestLabel" })?.type, let open = type.firstIndex(of: "<") else { return nil }
				return String(type[..<open])
			}
			rootLabelWrapper = lazyWrapper(ofLabelOn: rootProperties)
			redeclarerLabelWrapper = lazyWrapper(ofLabelOn: propertiesByTypeName["\(prefix)NestRedeclarer"])
			redeclarerBuildsOuter = propertiesByTypeName["\(prefix)NestRedeclarer"]?.contains { $0.label == "nestOuterBuilder" } ?? false
			rootBuildsOuterByValue = rootProperties.contains { $0.label == "nestOuter" }
		}

		/// `NestRedeclarer` also builds `NestOuter` itself, through an instantiator after its other one.
		let redeclarerBuildsOuter: Bool
		/// `NestRoot` also builds `NestOuter` by value, after its instantiator of it.
		let rootBuildsOuterByValue: Bool

		/// `NestInner` declares the instantiator of `NestOuter`, which closes the first cycle, before the one that opens
		/// the second.
		let closesFirstCycleFirst: Bool
		/// `NestThird` sits between `NestInner` and `NestRedeclarer`, which builds it again.
		let hasThirdCycle: Bool
		/// `NestReader` receives `nestLabel` only if available, and `NestRoot` declares none.
		let receivesOnlyIfAvailable: Bool
		/// Every instantiator of the tree is a `SendableInstantiator`.
		let isSendable: Bool
		/// The lazy wrapper `NestRoot` declares `nestLabel` in, or `nil` where it declares it by value or not at all.
		let rootLabelWrapper: String?
		/// The lazy wrapper `NestRedeclarer` declares `nestLabel` in, or `nil` where it declares it by value.
		let redeclarerLabelWrapper: String?

		/// The file of `ZNestMirror`, which names itself (`GraphFuzzerFixture.fileNameMarker`), as it declares no
		/// `@Instantiable` type, and whose `build()` builds `NestRoot`'s tree by hand: each function takes the
		/// `nestLabel` of the nearest `NestRedeclarer` above the type it builds, or `NestRoot`'s, and each `NestReader`
		/// is handed it.
		func mirrorSource(typeNamePrefix prefix: String) -> String {
			let instantiator = isSendable ? "SendableInstantiator" : "Instantiator"
			// Each function takes a closure that reads the label, so a label declared lazily is read only where a
			// `NestReader` is built, as SafeDI passes the wrapper through the functions lazy cycles close on and reads its
			// instance at the receive.
			func declaration(in wrapper: String?) -> (binding: String, read: String) {
				guard let wrapper else { return ("let nestLabel = \(prefix)NestLabel()", "{ nestLabel }") }
				return ("let nestLabel = \(wrapper)<\(prefix)NestLabel> { \(prefix)NestLabel() }", "{ nestLabel.instance }")
			}
			let redeclarerLabel = declaration(in: redeclarerLabelWrapper)
			let rootLabel = declaration(in: rootLabelWrapper)
			let function = isSendable ? "@Sendable func" : "func"
			let labelType = (isSendable ? "@escaping @Sendable () -> " : "@escaping () -> ") + "\(prefix)NestLabel" + (receivesOnlyIfAvailable ? "?" : "")
			let outerBuilder = "nestOuterBuilder: \(instantiator)<\(prefix)NestOuter> { outer(nestLabel: nestLabel) }"
			let secondCycleBuilder = hasThirdCycle
				? "nestThirdBuilder: \(instantiator)<\(prefix)NestThird> { third(nestLabel: nestLabel) }"
				: "nestRedeclarerBuilder: \(instantiator)<\(prefix)NestRedeclarer> { redeclarer() }"
			var lines = [
				"\(GraphFuzzerFixture.fileNameMarker)\(prefix)\(GraphFuzzerValueOraclePlan.nestedCycleMirrorName).swift",
				"enum \(prefix)\(GraphFuzzerValueOraclePlan.nestedCycleMirrorName) {",
				"\tstatic func build() -> \(prefix)NestRoot {",
				"\t\t\(function) outer(nestLabel: \(labelType)) -> \(prefix)NestOuter {",
				"\t\t\t\(prefix)NestOuter(",
				"\t\t\t\tnestInnerBuilder: \(instantiator)<\(prefix)NestInner> { inner(nestLabel: nestLabel) },",
				"\t\t\t\tnestReaderBuilder: \(instantiator)<\(prefix)NestReader> { \(prefix)NestReader(nestLabel: nestLabel()) }",
				"\t\t\t)",
				"\t\t}",
				"\t\t\(function) inner(nestLabel: \(labelType)) -> \(prefix)NestInner {",
				"\t\t\t\(prefix)NestInner(",
				"\t\t\t\t\(closesFirstCycleFirst ? outerBuilder : secondCycleBuilder),",
				"\t\t\t\t\(closesFirstCycleFirst ? secondCycleBuilder : outerBuilder)",
				"\t\t\t)",
				"\t\t}",
			]
			if hasThirdCycle {
				lines += [
					"\t\t\(function) third(nestLabel: \(labelType)) -> \(prefix)NestThird {",
					"\t\t\t\(prefix)NestThird(",
					"\t\t\t\tnestRedeclarerBuilder: \(instantiator)<\(prefix)NestRedeclarer> { redeclarer() },",
					"\t\t\t\tnestInnerBuilder: \(instantiator)<\(prefix)NestInner> { inner(nestLabel: nestLabel) }",
					"\t\t\t)",
					"\t\t}",
				]
			}
			lines += [
				"\t\t\(function) redeclarer() -> \(prefix)NestRedeclarer {",
				"\t\t\t\(redeclarerLabel.binding)",
				"\t\t\treturn \(prefix)NestRedeclarer(",
				"\t\t\t\tnestLabel: nestLabel,",
				(hasThirdCycle
					? "\t\t\t\tnestThirdBuilder: \(instantiator)<\(prefix)NestThird> { third(nestLabel: \(redeclarerLabel.read)) }"
					: "\t\t\t\tnestInnerBuilder: \(instantiator)<\(prefix)NestInner> { inner(nestLabel: \(redeclarerLabel.read)) }")
					+ (redeclarerBuildsOuter ? ",\n\t\t\t\tnestOuterBuilder: \(instantiator)<\(prefix)NestOuter> { outer(nestLabel: \(redeclarerLabel.read)) }" : ""),
				"\t\t\t)",
				"\t\t}",
			]
			if receivesOnlyIfAvailable {
				lines.append("\t\treturn \(prefix)NestRoot(nestOuterBuilder: \(instantiator)<\(prefix)NestOuter> { outer(nestLabel: { nil }) }\(rootBuildsOuterByValue ? ", nestOuter: outer(nestLabel: { nil })" : ""))")
			} else {
				lines += [
					"\t\t\(rootLabel.binding)",
					"\t\treturn \(prefix)NestRoot(nestLabel: nestLabel, nestOuterBuilder: \(instantiator)<\(prefix)NestOuter> { outer(nestLabel: \(rootLabel.read)) }\(rootBuildsOuterByValue ? ", nestOuter: outer(nestLabel: \(rootLabel.read))" : ""))",
				]
			}
			lines += ["\t}", "}"]
			return lines.joined(separator: "\n") + "\n"
		}
	}

	/// The name, after the graph's prefix, of the root that builds `PinHost` in the value-oracle fixture of a graph with
	/// a `pinnedPlacePair`. It is no root of the graph, whose mock the value oracle would make: a root's mock rejects
	/// `PinHost`'s tree by design. It sorts after every type name of the graph, as a mirror's does.
	static let pinnedPlaceRootName = "ZPinRoot"

	/// `probe`, which calls `mockedType`’s mock of another graph, beside the mirror of the same mock in this one, which declares
	/// types that the other leaves for the mock to take: each argument that this graph’s mock takes too is the sample its mirror
	/// forwards, and each of the others the new object the mirror builds. `nil` where this graph has no mirror that sets the
	/// same optional values, or a type can’t be made with nothing.
	func finishedAppProbe(for probe: DifferentialValueProbe, ofMockedType mockedType: String, mockFile: String) -> DifferentialValueProbe? {
		let overridesLabel = "safeDIOverrides:"
		let nameParts = probe.name.components(separatedBy: overridesLabel)
		let setLabels = nameParts.count == 2 ? Set(nameParts[1].split(whereSeparator: { " ():".contains($0) }).map(String.init)) : []
		func label(ofArgument argument: String) -> String {
			String(argument.prefix { $0 != ":" })
		}
		guard let mirror = (setLabels.isEmpty ? mirrors : mirrorsHandingOptionalValues).first(where: { $0.mockedTypeName == mockedType }),
		      Set(mirror.optionalValueArguments.map(label(ofArgument:))) == setLabels
		else { return nil }
		let takenArguments = Dictionary(uniqueKeysWithValues: mirror.mockArguments.map { (label(ofArgument: $0), $0) })
		var arguments = [String]()
		for parameter in GraphFuzzerMockOverrides.requiredParameters(mockFile) {
			if let argument = takenArguments[parameter.label] {
				arguments.append(argument)
			} else {
				let type = parameter.type.contains("@autoclosure") ? GraphFuzzerSampleValues.functionSignature(of: parameter.type)?.returnType : parameter.type
				guard let type else { return nil }
				let builtType = GraphFuzzerMirrorTypes.instantiatedType(of: type)
				guard GraphFuzzerMockMirrorModel(fixture: fixture).types[builtType]?.dependencies.isEmpty == true else { return nil }
				if builtType == type {
					arguments.append("\(parameter.label): \(type)()")
				} else if GraphFuzzerMirrorTypes.lazilyInstantiatedInstanceType(of: type) == builtType {
					arguments.append("\(parameter.label): \(type) { \(builtType)() }")
				} else {
					return nil
				}
			}
		}
		guard takenArguments.count + arguments.count(where: { !mirror.mockArguments.contains($0) }) == arguments.count else { return nil }
		if !mirror.optionalValueArguments.isEmpty {
			arguments.append("\(overridesLabel) .init(\(mirror.optionalValueArguments.joined(separator: ", ")))")
		}
		return DifferentialValueProbe(name: probe.name, expression: "\(mockedType).mock(\(arguments.joined(separator: ", ")))", knownRightExpression: mirror.knownRightExpression)
	}

	/// The value-oracle fixture: `fixture`, or the same graph drawn storing every parameter, with `generateMock: true`
	/// on every root and the mirrors' files after the graph's own, and, in the fixture the comparator compiles, the file
	/// of the override oracle's record (`GraphFuzzerOverrideSentinel`), which the tool does not read.
	func valueOracleFixture(storingEveryParameter: Bool) -> GraphFuzzerFixture {
		let base = storingEveryParameter ? storingFixture : fixture
		let conformance = Self.mirrorConformance(of: fixture)
		var swiftFileContent = base.swiftFileContent.map { $0.replacingOccurrences(of: "@Instantiable(isRoot: true)\n", with: "@Instantiable(isRoot: true, generateMock: true)\n") }
		swiftFileContent += (mirrors + mirrorsHandingOptionalValues).map { $0.source(conformance: conformance) }
		if pinnedPlacePair != nil {
			swiftFileContent.append(Self.pinnedPlaceRootSource(typeNamePrefix: fixture.typeNamePrefix, conformance: conformance))
		}
		if let nestedCycleShape {
			swiftFileContent.append(nestedCycleShape.mirrorSource(typeNamePrefix: fixture.typeNamePrefix))
		}
		if storingEveryParameter {
			swiftFileContent.append(GraphFuzzerOverrideSentinel.source(typeNamePrefix: fixture.typeNamePrefix))
		}
		return GraphFuzzerFixture(seed: fixture.seed, swiftFileContent: swiftFileContent)
	}

	/// The source of the root that builds `PinHost` for `pinnedPlacePair`, which conforms to what the mirrors conform to.
	private static func pinnedPlaceRootSource(typeNamePrefix: String, conformance: String) -> String {
		var lines = ["@Instantiable(isRoot: true)", "public final class \(typeNamePrefix)\(pinnedPlaceRootName): Instantiable\(conformance) {"]
		lines += [
			"\tpublic init(pinHost: \(typeNamePrefix)PinHost) {",
			"\t\tself.pinHost = pinHost",
			"\t}",
			"",
			"\t@Instantiated let pinHost: \(typeNamePrefix)PinHost",
			"}",
		]
		return lines.joined(separator: "\n") + "\n"
	}

	/// The pairs the oracle compares: each root's mock with its production build, then each mirrored mock with its
	/// mirror's value, then `pinnedPlacePair` and `nestedCyclePair`. Never a mirror itself, which builds the mocked type's dependencies the
	/// mocked type does not hold.
	var probePairs: [DifferentialValueProbePair] {
		var pairs = rootTypeNames.map { DifferentialValueProbePair(name: "\($0).mock()", featureExpression: "\($0).mock()", knownRightExpression: "\($0)()") }
		pairs += (mirrors + mirrorsHandingOptionalValues).map { DifferentialValueProbePair(name: $0.pairName, featureExpression: $0.featureExpression, knownRightExpression: $0.knownRightExpression) }
		if let pinnedPlacePair {
			pairs.append(pinnedPlacePair)
		}
		if let nestedCyclePair {
			pairs.append(nestedCyclePair)
		}
		return pairs
	}

	/// The shapes the compared pairs show, each with the number of pairs that show it.
	var shapeCounts: [GraphFuzzerValueOracleShape: Int] {
		var counts = [GraphFuzzerValueOracleShape: Int]()
		for shapes in rootShapes.values {
			for shape in shapes {
				counts[shape, default: 0] += 1
			}
		}
		for mirror in mirrors {
			for shape in mirror.shapes {
				counts[shape, default: 0] += 1
			}
		}
		return counts
	}

	/// What the mirror conforms to beyond `Instantiable`, as the graph's types do: `Sendable` in a graph whose roots are
	/// `Sendable`, `@unchecked Sendable` in a graph that mixes `Sendable` wrappers with others, since it stores wrappers,
	/// and nothing in a graph of wrappers that are not `Sendable`.
	private static func mirrorConformance(of fixture: GraphFuzzerFixture) -> String {
		let rootDeclaration = "final class \(fixture.typeNamePrefix)Root0: Instantiable, Sendable {"
		if fixture.swiftFileContent.contains(where: { $0.contains(rootDeclaration) }) {
			return ", Sendable"
		} else if fixture.swiftFileContent.contains(where: { $0.contains("Protocol, @unchecked Sendable {") }) {
			return ", @unchecked Sendable"
		} else {
			return ""
		}
	}

	/// The type names the fixture declares that do not sort before every mirror's name.
	private static func typeNamesSortingAfterMirrors(in fixture: GraphFuzzerFixture, mirrors: [GraphFuzzerMockMirror]) -> [String] {
		guard let firstMirrorName = mirrors.map(\.name).min() else { return [] }
		var names = Set<String>()
		for content in fixture.swiftFileContent {
			for keyword in ["class ", "protocol ", "enum ", "struct ", "extension "] {
				var searchStart = content.startIndex
				while let range = content.range(of: keyword + fixture.typeNamePrefix, range: searchStart..<content.endIndex) {
					let nameStart = content.index(range.lowerBound, offsetBy: keyword.count)
					names.insert(String(content[nameStart...].prefix { $0.isLetter || $0.isNumber || $0 == "_" }))
					searchStart = range.upperBound
				}
			}
		}
		return names.filter { $0 >= firstMirrorName }.sorted()
	}

	/// The shapes each root's production tree shows.
	private static func rootShapes(of model: GraphFuzzerMockMirrorModel, rootTypeNames: [String]) -> [String: Set<GraphFuzzerValueOracleShape>] {
		var shapesByRoot = [String: Set<GraphFuzzerValueOracleShape>]()
		for rootTypeName in rootTypeNames {
			var shapes = Set<GraphFuzzerValueOracleShape>()
			var receiversByProperty = [GraphFuzzerMirrorProperty: Set<String>]()
			var declaredProperties = Set<GraphFuzzerMirrorProperty>()
			// The walk visits each path of the root's tree, so it stops after 10,000 visits rather than grow with the paths
			// of a dense graph. A corpus graph holds at most about a dozen sparsely connected types, far fewer paths than
			// that. A truncated walk would count fewer shapes, which moves a pin (`corpusValueOracleCounts`).
			var visits = 0
			/// Walks each path of the root's tree, with the properties each scope on the path declares, nearest last.
			func visit(_ typeName: String, path: [String], declarationsOnPath: [Set<GraphFuzzerMirrorProperty>]) {
				visits += 1
				guard visits < 10_000 else { return }
				for dependency in model.types[typeName]?.dependencies ?? [] {
					let receivedProperty: GraphFuzzerMirrorProperty
					switch dependency.source {
					case .received:
						receivedProperty = dependency.property
					case let .aliased(fulfillingProperty, _):
						receivedProperty = fulfillingProperty
					case .instantiated, .forwarded:
						continue
					}
					receiversByProperty[receivedProperty.validatedForDependencyCycles.unwrapped, default: []].insert(typeName)
					let declaringScopeCount = declarationsOnPath.count { declarations in
						declarations.contains(receivedProperty) || declarations.contains(receivedProperty.unwrapped)
					}
					if declaringScopeCount >= 2 {
						shapes.insert(.rootTreeLabelDeclaredAtTwoDepthsAboveReceiver)
					}
				}
				let propertiesToGenerate = model.propertiesToGenerate(ofTypeNamed: typeName)
				let declarations = model.propertiesToDeclare(ofTypeNamed: typeName, generating: propertiesToGenerate)
					.union(model.types[typeName]?.forwardedReceivableProperties ?? [])
				declaredProperties.formUnion(declarations.map(\.validatedForDependencyCycles.unwrapped))
				for case let .instantiated(_, childTypeName, _) in propertiesToGenerate where !path.contains(childTypeName) {
					visit(childTypeName, path: path + [childTypeName], declarationsOnPath: declarationsOnPath + [declarations])
				}
			}
			visit(rootTypeName, path: [rootTypeName], declarationsOnPath: [])
			if receiversByProperty.contains(where: { $0.value.count >= 2 && declaredProperties.contains($0.key) }) {
				shapes.insert(.rootTreePropertyReceivedByTwoOrMoreTypes)
			}
			shapesByRoot[rootTypeName] = shapes
		}
		return shapesByRoot
	}
}

/// What the value oracle reads from a generated mock: whether it takes a required parameter, and what its
/// `SafeDIOverrides` says it builds beside the mocked type, which the mirror model must agree with.
enum GraphFuzzerMockOverrides {
	/// Whether the generated `mock()` in `contents` takes no parameter without a default value. A mock without
	/// parameters is declared on one line, `static func mock() -> T {`; one with parameters lists them a line each.
	static func takesNoRequiredParameter(_ contents: String) -> Bool {
		mockParameters(contents).allSatisfy { $0.contains(" = ") }
	}

	/// The parameters of the generated `mock()` in `contents` without a default value, in the mock's order, each as the
	/// property it takes: its label, and its type without `@escaping`.
	static func requiredParameters(_ contents: String) -> [GraphFuzzerMirrorProperty] {
		mockParameters(contents).filter { !$0.contains(" = ") }.compactMap { parameter in
			let declaration = parameter.hasSuffix(",") ? parameter.dropLast() : Substring(parameter)
			guard let colon = declaration.firstIndex(of: ":") else { return nil }
			let type = declaration[declaration.index(after: colon)...].trimmingCharacters(in: .whitespaces)
			return GraphFuzzerMirrorProperty(
				label: String(declaration[..<colon]),
				type: type.replacingOccurrences(of: "@escaping ", with: ""),
			)
		}
	}

	/// The parameters of the generated `mock()` in `contents`, one per line as declared.
	static func mockParameters(_ contents: String) -> [String] {
		let lines = contents.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
		let signature = lines.drop { !$0.contains("static func mock(") }
		guard signature.first?.hasSuffix("static func mock(") == true else { return [] }
		return Array(signature.dropFirst().prefix { !$0.hasPrefix(")") })
	}

	/// The parameters of the `SafeDIOverrides` initializer in `contents`, as `(label, type)`.
	static func overrideFields(_ contents: String) -> [(label: String, type: String)] {
		let lines = contents.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
		guard let structStart = lines.firstIndex(of: "struct SafeDIOverrides {") else { return [] }
		return initializerFields(ofStructAt: structStart, in: lines)
	}

	/// The labeled parameters of the initializer of each type's `SafeDIMockConfiguration` that `generatedFiles` declare,
	/// as `(label, type)` in the initializer's order, by the type's name as its extension spells it. The unlabeled
	/// builder, which the initializer takes last, is left out.
	static func configurationFieldsByTypeName(in generatedFiles: [String: String]) -> [String: [(label: String, type: String)]] {
		var fieldsByTypeName = [String: [(label: String, type: String)]]()
		for fileName in generatedFiles.keys.sorted() {
			let lines = (generatedFiles[fileName] ?? "").split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
			var extendedTypeName: String?
			for (index, line) in lines.enumerated() {
				if line.hasPrefix("extension "), line.hasSuffix(" {") {
					extendedTypeName = String(line.dropFirst("extension ".count).dropLast(" {".count))
				} else if line == "struct SafeDIMockConfiguration {", let extendedTypeName {
					fieldsByTypeName[extendedTypeName] = initializerFields(ofStructAt: index, in: lines).filter { !$0.label.hasPrefix("_ ") }
				}
			}
		}
		return fieldsByTypeName
	}

	/// The parameters of the first initializer after the line at `structStart` in `lines`, as `(label, type)`.
	private static func initializerFields(ofStructAt structStart: Int, in lines: [String]) -> [(label: String, type: String)] {
		guard let initializerStart = lines[structStart...].firstIndex(of: "init(") else { return [] }
		return lines[(initializerStart + 1)...].prefix { !$0.hasPrefix(")") }.compactMap { line in
			guard let colon = line.firstIndex(of: ":") else { return nil }
			var type = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
			if let defaultStart = type.range(of: " = ", options: .backwards) {
				type = String(type[..<defaultStart.lowerBound])
			}
			return (String(line[..<colon]), type)
		}
	}

	/// The type each field of `fields` builds beside the mocked type, by its concrete type's name: the configured type
	/// of a configuration field, or the return type of a builder closure field, with each erased type of the base corpus
	/// named by the concrete type it erases: `AnyT<n>` and `AnyTupleChild` by `T<n>` and `TupleChild`,
	/// `AnyIfAvailableToken` by `IfAvailableToken`, and `AnyActorClassLeaf` by `ActorClassLeaf`.
	static func builtTypeNames(of fields: [(label: String, type: String)], typeNamePrefix: String) -> [String] {
		fields.compactMap { field -> String? in
			let builtType: String
			if field.type.hasSuffix(".SafeDIMockConfiguration") {
				builtType = String(field.type.dropLast(".SafeDIMockConfiguration".count))
			} else if field.type.hasPrefix("("), field.type.hasSuffix(")?"), let arrow = field.type.range(of: " -> ", options: .backwards) {
				builtType = String(field.type[arrow.upperBound...].dropLast(")?".count))
			} else {
				return nil
			}
			return builtType
				.replacingOccurrences(of: "\(typeNamePrefix)AnyT", with: "\(typeNamePrefix)T")
				.replacingOccurrences(of: "\(typeNamePrefix)AnyIfAvailableToken", with: "\(typeNamePrefix)IfAvailableToken")
				.replacingOccurrences(of: "\(typeNamePrefix)AnyActorClassLeaf", with: "\(typeNamePrefix)ActorClassLeaf")
		}.sorted()
	}

	/// How many of `fields` are `onlyIfAvailable` overrides: an optional value that is neither a builder closure nor a
	/// configuration.
	static func onlyIfAvailableOverrideCount(of fields: [(label: String, type: String)]) -> Int {
		fields.count(where: isOnlyIfAvailableOverride)
	}

	/// Whether `field` is an `onlyIfAvailable` override: an optional value that is neither a builder closure nor a
	/// configuration.
	static func isOnlyIfAvailableOverride(_ field: (label: String, type: String)) -> Bool {
		field.type.hasSuffix("?") && !(field.type.hasPrefix("(") && field.type.contains(" -> "))
	}

	/// How the generated mock in `contents` disagrees with `expectation`, what the model says the mock of the same type
	/// builds, or `nil`: the types it builds beside the mocked type, as multisets, and the number of its `onlyIfAvailable`
	/// overrides. Labels are not compared, since sibling disambiguation renames them.
	static func disagreement(between expectation: GraphFuzzerMockRootExpectation, andMockFile contents: String, typeNamePrefix: String) -> String? {
		let fields = overrideFields(contents)
		let builtTypeNames = builtTypeNames(of: fields, typeNamePrefix: typeNamePrefix)
		let overrideCount = onlyIfAvailableOverrideCount(of: fields)
		guard builtTypeNames != expectation.builtTypeNames || overrideCount != expectation.onlyIfAvailableOverrideCount else { return nil }
		return """
		`\(expectation.mockedTypeName).mock()` builds \(builtTypeNames) beside `\(expectation.mockedTypeName)` and takes \(overrideCount) onlyIfAvailable overrides; the mirror model builds \(expectation.builtTypeNames) and expects \(expectation.onlyIfAvailableOverrideCount).
		"""
	}
}

/// The value oracle's run of a base corpus graph the tool accepts: its plan, and the tool's outcome over the
/// value-oracle fixture, which the oracle compiles from the same graph drawn storing every parameter, since storing
/// changes nothing the tool generates. The outcome is `nil` when the model disagrees with a generated mock, which
/// fails the graph before the tool runs again.
struct GraphFuzzerValueOracleRun {
	let plan: GraphFuzzerValueOraclePlan
	let outcome: GraphFuzzerToolOutcome?

	/// The graph the comparator compares: the value-oracle fixture drawn storing every parameter, with what the tool
	/// generated for it, and the plan's pairs followed by the override oracle's, or `nil` when the tool did not accept the
	/// fixture.
	var valueGraph: DifferentialValueGraph? {
		guard case let .accepted(generatedFiles, _) = outcome else { return nil }
		return DifferentialValueGraph(
			name: "seed \(plan.fixture.seed), value oracle",
			path: DifferentialValuePath(fixture: plan.valueOracleFixture(storingEveryParameter: true), generatedFiles: generatedFiles),
			probePairs: plan.probePairs + overrideProbes.map(\.pair) + everyDepthOverrideProbes.map(\.pair) + leafOverrideProbes.map(\.pair),
			samples: plan.forwardedPropertiesSamples,
			creationOrderScope: plan.creationOrderScope,
		)
	}

	/// The override oracle's probes of the value-oracle run's mocks (`GraphFuzzerValueOraclePlan.overrideProbes`), none
	/// when the tool did not accept the fixture.
	var overrideProbes: [GraphFuzzerOverrideProbe] {
		guard case let .accepted(generatedFiles, _) = outcome else { return [] }
		return plan.overrideProbes(generatedFiles: generatedFiles)
	}

	/// The every-depth override probes of the value-oracle run's mocks
	/// (`GraphFuzzerValueOraclePlan.everyDepthOverrideProbes`), none when the tool did not accept the fixture.
	var everyDepthOverrideProbes: [GraphFuzzerEveryDepthOverrideProbe] {
		guard case let .accepted(generatedFiles, _) = outcome else { return [] }
		return plan.everyDepthOverrideProbes(generatedFiles: generatedFiles)
	}

	/// The probes that set every leaf field and leave each configuration its own builder
	/// (`GraphFuzzerValueOraclePlan.everyDepthOverrideProbes(generatedFiles:leavingConfigurationsTheirBuilders:)`), none
	/// when the tool did not accept the fixture.
	var leafOverrideProbes: [GraphFuzzerEveryDepthOverrideProbe] {
		guard case let .accepted(generatedFiles, _) = outcome else { return [] }
		return plan.everyDepthOverrideProbes(generatedFiles: generatedFiles, leavingConfigurationsTheirBuilders: true)
	}

	/// The drawn graph's mock files, by name, that the value-oracle run generates otherwise even once both are read as
	/// `GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks` reads them, or not at all (R6): the oracle would judge
	/// other code than the corpus's.
	var drawnMockFileNamesChanged: [String] {
		guard let (drawnMockFiles, valueOracleFiles) = filesWithHomesRestored else { return [] }
		return drawnMockFiles.keys.sorted().filter { fileName in
			!Self.isAlike(valueOracleFiles[fileName], drawnMockFiles[fileName])
		}
	}

	/// The drawn graph's mock files, by name, that R6 passes only because they match once
	/// `GraphFuzzerMockOverrides.matchOnceBuilderFunctionsAreShapedAlike(_:_:)` merges a type's identical homes or splits
	/// a builder function several places share: a type the value-oracle graph builds at more or fewer places can have
	/// more or fewer homes, which hold one construction, and a module that generates more mocks can make two places share
	/// one builder function, which builds for each what a function of its own would, so the mocks build the same values
	/// in the same order. The corpus pins their count, so that the allowance stays visible.
	var drawnMockFileNamesMatchingOnlyAfterMergingHomes: [String] {
		guard let (drawnMockFiles, valueOracleFiles) = filesWithHomesRestored else { return [] }
		return drawnMockFiles.keys.sorted().filter { fileName in
			guard let valueOracleFile = valueOracleFiles[fileName], let drawnFile = drawnMockFiles[fileName] else { return false }
			let comparableValueOracleFile = GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(valueOracleFile, againstCorpusRuns: drawnFile)
			let comparableDrawnFile = GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(drawnFile)
			return comparableValueOracleFile != comparableDrawnFile
				&& GraphFuzzerMockOverrides.matchOnceBuilderFunctionsAreShapedAlike(comparableValueOracleFile, comparableDrawnFile)
		}
	}

	/// The drawn graph's mock files, by name, that the value-oracle run generates otherwise, but alike once both are read
	/// as `GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks` reads them: the files R6's allowance passes, which the
	/// corpus pins by count so that the allowance stays visible when a generator change widens it.
	var drawnMockFileNamesMatchingOnlyAfterNormalization: [String] {
		guard let (drawnMockFiles, valueOracleFiles) = filesWithHomesRestored else { return [] }
		return drawnMockFiles.keys.sorted().filter { fileName in
			guard let valueOracleFile = valueOracleFiles[fileName], let drawnFile = drawnMockFiles[fileName] else { return false }
			return valueOracleFile != drawnFile
				&& GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(valueOracleFile, againstCorpusRuns: drawnFile) == GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(drawnFile)
		}
	}

	/// The drawn graph's mock files, by name, that R6 passes only because `GraphFuzzerRestoredHomes.readingPlacesAsOneMocks(_:)`
	/// reads the places their loops enter as each mock alone would number them: read as the module numbers them, the two
	/// runs' files differ. The corpus pins their count, so that the allowance stays visible.
	var drawnMockFileNamesMatchingOnlyAfterReadingPlacesAsOneMocks: [String] {
		guard let (drawnMockFiles, valueOracleFiles) = filesWithHomesRestored, let (numberedDrawnMockFiles, numberedValueOracleFiles) = filesWithHomesRestoredAsTheModuleNumbersPlaces else { return [] }
		return drawnMockFiles.keys.sorted().filter { fileName in
			Self.isAlike(valueOracleFiles[fileName], drawnMockFiles[fileName])
				&& !Self.isAlike(numberedValueOracleFiles[fileName], numberedDrawnMockFiles[fileName])
		}
	}

	/// Whether R6 finds a value-oracle run's file and the corpus run's of the same name alike.
	private static func isAlike(_ valueOracleFile: String?, _ drawnFile: String?) -> Bool {
		guard let valueOracleFile, let drawnFile else { return valueOracleFile == drawnFile }
		let comparableValueOracleFile = GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(valueOracleFile, againstCorpusRuns: drawnFile)
		let comparableDrawnFile = GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(drawnFile)
		return comparableValueOracleFile == comparableDrawnFile
			|| GraphFuzzerMockOverrides.matchOnceBuilderFunctionsAreShapedAlike(comparableValueOracleFile, comparableDrawnFile)
			|| GraphFuzzerMockOverrides.matchOnceFurtherRoundsReadNoOverrides(comparableValueOracleFile, comparableDrawnFile)
	}

	/// The drawn graph's mock files, by name, that R6 passes only because
	/// `GraphFuzzerMockOverrides.matchOnceFurtherRoundsReadNoOverrides(_:_:)` leaves out the overrides that a loop's further
	/// rounds read in the value-oracle run alone. The corpus pins their count, so that the allowance stays visible.
	var drawnMockFileNamesMatchingOnlyAfterLeavingOutOverridesOfFurtherRounds: [String] {
		guard let (drawnMockFiles, valueOracleFiles) = filesWithHomesRestored else { return [] }
		return drawnMockFiles.keys.sorted().filter { fileName in
			guard let valueOracleFile = valueOracleFiles[fileName], let drawnFile = drawnMockFiles[fileName] else { return false }
			let comparableValueOracleFile = GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(valueOracleFile, againstCorpusRuns: drawnFile)
			let comparableDrawnFile = GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(drawnFile)
			return comparableValueOracleFile != comparableDrawnFile
				&& !GraphFuzzerMockOverrides.matchOnceBuilderFunctionsAreShapedAlike(comparableValueOracleFile, comparableDrawnFile)
				&& GraphFuzzerMockOverrides.matchOnceFurtherRoundsReadNoOverrides(comparableValueOracleFile, comparableDrawnFile)
		}
	}

	/// The corpus run's mock files and the value-oracle run's files, each with its homes put back as the local functions
	/// of the `mock()`s that reach them (`GraphFuzzerRestoredHomes`), or `nil` where the tool did not accept the fixture.
	/// Which file hosts a type's home, and whether a module writes a home at all, follow which mocks it generates, so a
	/// root's mock can move or add a home where no drawn mock changed; each home's text is still compared, inline. The
	/// places a mock's loops enter are read as the mock alone would number them, for the module numbers them for all of its
	/// mocks (`GraphFuzzerRestoredHomes.readingPlacesAsOneMocks(_:)`).
	private var filesWithHomesRestored: (drawnMockFiles: [String: String], valueOracleFiles: [String: String])? {
		filesWithHomesRestoredAsTheModuleNumbersPlaces.map { drawnMockFiles, valueOracleFiles in
			(drawnMockFiles.mapValues(GraphFuzzerRestoredHomes.readingPlacesAsOneMocks), valueOracleFiles.mapValues(GraphFuzzerRestoredHomes.readingPlacesAsOneMocks))
		}
	}

	/// `filesWithHomesRestored`, with each mock's places entered as its module numbers them.
	private var filesWithHomesRestoredAsTheModuleNumbersPlaces: (drawnMockFiles: [String: String], valueOracleFiles: [String: String])? {
		guard case let .accepted(valueOracleFiles, _) = outcome else { return nil }
		return (
			GraphFuzzerRestoredHomes.restoring(plan.drawnMockFiles),
			GraphFuzzerRestoredHomes.restoring(valueOracleFiles),
		)
	}
}

extension GraphFuzzerMockOverrides {
	/// `contents`, a generated mock file, without the blocks that declare a type's `SafeDIMockConfiguration` and no
	/// `mock()`.
	static func removingConfigurations(from contents: String) -> String {
		contents.components(separatedBy: "\n#if DEBUG\n").enumerated().compactMap { index, block in
			index > 0 && block.contains("struct SafeDIMockConfiguration") && !block.contains("static func mock(") ? nil : block
		}.joined(separator: "\n#if DEBUG\n").trimmingCharacters(in: .whitespacesAndNewlines)
	}

	/// `valueOracleFile`, a mock file of the value-oracle run, as `comparableWithAnotherRunsMocks(_:)` reads it, and
	/// without each type's home (an extension that declares its `__safeDI_mockBuilder`) where the corpus run's file of the
	/// same name, `corpusFile`, declares neither that home nor that type's configuration: a home takes its type's
	/// configuration, so a root's mock that needs the configuration where no drawn mock did can need its home too (base
	/// corpus seed 0, `S0_Ext`). Keyed by type: a home whose configuration the corpus run also declares stays compared.
	static func comparableWithAnotherRunsMocks(_ valueOracleFile: String, againstCorpusRuns corpusFile: String) -> String {
		let corpusConfiguredTypes = Set(blocks(of: corpusFile).compactMap { declaresConfiguration($0) ? extendedTypeName(of: $0) : nil })
		let corpusHomedTypes = Set(blocks(of: corpusFile).compactMap { declaresHome($0) ? extendedTypeName(of: $0) : nil })
		let kept = blocks(of: valueOracleFile).enumerated().compactMap { index, block -> String? in
			guard index > 0, declaresHome(block), let typeName = extendedTypeName(of: block), !corpusHomedTypes.contains(typeName), !corpusConfiguredTypes.contains(typeName) else { return block }
			return nil
		}
		return comparableWithAnotherRunsMocks(kept.joined(separator: blockSeparator))
	}

	/// Whether `first` and `second`, two runs' mock files with their homes restored as local functions, are equal once
	/// each merges a type's homes that one body declares alike: a later home whose parameters and body equal an earlier
	/// sibling's is dropped and its calls call the earlier one. Only the homes of a type whose count of homes differs
	/// between the two files merge, so every construction stays compared: a merged home builds what the kept one builds.
	static func matchOnceHomesMerge(_ first: String, _ second: String) -> Bool {
		let firstHomes = localHomes(in: first.components(separatedBy: "\n"))
		let secondHomes = localHomes(in: second.components(separatedBy: "\n"))
		let firstCounts = Dictionary(firstHomes.map { ($0.builtType, 1) }, uniquingKeysWith: +)
		let secondCounts = Dictionary(secondHomes.map { ($0.builtType, 1) }, uniquingKeysWith: +)
		let typesWhoseHomeCountChanged = Set(firstCounts.keys).union(secondCounts.keys).filter { firstCounts[$0] != secondCounts[$0] }
		guard !typesWhoseHomeCountChanged.isEmpty else { return false }
		return mergingHomes(of: typesWhoseHomeCountChanged, in: first) == mergingHomes(of: typesWhoseHomeCountChanged, in: second)
	}

	/// Whether `first` and `second`, two runs' mock files with their homes restored as local functions, are equal once
	/// each merges a type's identical homes (`matchOnceHomesMerge(_:_:)`), or once each declares its builder functions in
	/// one form whichever places share them (`GraphFuzzerRestoredHomes.splittingSharedBuilderFunctions(_:)`), then merging
	/// homes too, or once each reads the `mock()`'s own values in its functions and declares them as it calls them
	/// (`GraphFuzzerRestoredHomes.declaringFunctionsAsFirstCalled(_:)`): every construction stays compared, each where one
	/// place builds it.
	static func matchOnceBuilderFunctionsAreShapedAlike(_ first: String, _ second: String) -> Bool {
		guard !matchOnceHomesMerge(first, second) else { return true }
		let splitFirst = GraphFuzzerRestoredHomes.splittingSharedBuilderFunctions(first)
		let splitSecond = GraphFuzzerRestoredHomes.splittingSharedBuilderFunctions(second)
		guard splitFirst != splitSecond, !matchOnceHomesMerge(splitFirst, splitSecond) else { return true }
		// Copies of one function for two places of one label share a name, so the texts with the function whole are read too
		// (base corpus seed 3559).
		return [(splitFirst, splitSecond), (first, second)].contains { first, second in
			GraphFuzzerRestoredHomes.declaringFunctionsAsFirstCalled(first) == GraphFuzzerRestoredHomes.declaringFunctionsAsFirstCalled(second)
		}
	}

	/// Whether `valueOracleFile` and `drawnFile`, two runs' mock files as `comparableWithAnotherRunsMocks(_:)` reads them, are
	/// equal once both leave out the overrides that a loop's further rounds read
	/// (`if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0) } else { Leaf(t0: t0) }` is
	/// read as `Leaf(t0: t0)`), where the value-oracle run reads each override that the corpus run reads, in a function of the
	/// same name, with the same arguments and beside the same construction.
	///
	/// A further round enters a type anew only where some mock of the module configures that type, so a root's mock that
	/// builds a mocked type makes the type's own mock read overrides there that the corpus run's has no configuration for
	/// (base corpus seed 1764). Without an override both build the same values. Each such read is of the builder of the type
	/// entered, `configuration.safeDIBuilder`, or of the override that bears the name of the constant it's read for (base
	/// corpus seed 241), and hands it what the construction beside it takes; the value-oracle run may read no other override
	/// more. An override that only the corpus run reads is one the value-oracle run lost, and stays a
	/// difference.
	///
	/// `valueOracleFixtureFailure_reportsChangedDrawnMock_whenMoreThanTheOverridesOfALoopsFurtherRoundsChanges(change:)` and
	/// `valueOracleFixtureFailure_reportsChangedDrawnMock_whenAnOverrideOfALoopsFurtherRoundChanges(change:)` plant what else
	/// may change in such a mock.
	static func matchOnceFurtherRoundsReadNoOverrides(_ valueOracleFile: String, _ drawnFile: String) -> Bool {
		let (valueOracleText, valueOracleReads) = leavingOutOverridesOfFurtherRounds(in: valueOracleFile)
		let (drawnText, drawnReads) = leavingOutOverridesOfFurtherRounds(in: drawnFile)
		return drawnReads.allSatisfy { read, count in valueOracleReads[read, default: 0] >= count }
			&& valueOracleReads.allSatisfy { read, count in count == drawnReads[read, default: 0] || read.takesWhatItsConstructionTakes }
			&& (valueOracleText == drawnText || matchOnceBuilderFunctionsAreShapedAlike(valueOracleText, drawnText))
	}

	/// An override that a loop's further round reads, with what is built there: the function, the field, the call of the
	/// override with its arguments, and the construction without one.
	private struct FurtherRoundRead: Hashable {
		let function: String
		/// The constant that the line declares with what it reads, or `nil` where the line declares none.
		let constant: String?
		let field: String
		let call: String
		let construction: String

		/// Whether the override is the builder of the type entered, or that of the constant it's read for, and takes what
		/// `construction` takes, in the same order.
		var takesWhatItsConstructionTakes: Bool {
			guard field == "__safeDI_entered.configuration.\(constant ?? "safeDIBuilder")", var arguments = Self.arguments(of: construction) else { return false }
			// An erased type wraps the construction: `AnyLeaf(Leaf(t0: t0))`.
			while let wrappedArguments = Self.arguments(of: arguments), !arguments.prefix(while: { $0 != "(" }).contains(":") {
				arguments = wrappedArguments
			}
			let values = arguments.isEmpty ? [] : arguments.components(separatedBy: ", ").map { $0.components(separatedBy: ": ").dropFirst().joined(separator: ": ") }
			return call == "safeDIBuilder(\(values.joined(separator: ", ")))"
		}

		/// What `call` has between its first parenthesis and the one it ends with, or `nil` where it ends with none.
		private static func arguments(of call: String) -> String? {
			guard call.hasSuffix(")"), let opening = call.firstIndex(of: "(") else { return nil }
			return String(call[call.index(after: opening)...].dropLast())
		}
	}

	/// `contents` with what it builds without an override in place of each override read from `__safeDI_entered`, and how
	/// often it reads each. A mock that may leave a place out reads it as `if !__safeDI_entered.isLeftOut, let …`: a place
	/// left out is handed a new configuration, which holds no override, so both forms count as one read.
	private static func leavingOutOverridesOfFurtherRounds(in contents: String) -> (text: String, reads: [FurtherRoundRead: Int]) {
		let contents = contents.replacingOccurrences(of: "if !__safeDI_entered.isLeftOut, let safeDIBuilder = __safeDI_entered.", with: "if let safeDIBuilder = __safeDI_entered.")
		let opening = "if let safeDIBuilder = "
		var text = contents
		var reads = [FurtherRoundRead: Int]()
		var searchEnd = text.endIndex
		// From the last read to the first, so that one inside another's arguments is left out before it.
		while let start = text.range(of: opening, options: .backwards, range: text.startIndex..<searchEnd) {
			searchEnd = start.lowerBound
			guard let builderCall = text.range(of: " { ", range: start.upperBound..<text.endIndex) else { continue }
			let field = String(text[start.upperBound..<builderCall.lowerBound])
			guard field.contains("__safeDI_entered."), !field.contains("\n"),
			      let builderCallEnd = closingBrace(of: text.index(after: builderCall.lowerBound), in: text),
			      let fallback = text.range(of: "} else { ", options: .anchored, range: builderCallEnd..<text.endIndex),
			      let end = closingBrace(of: text.index(fallback.upperBound, offsetBy: -2), in: text)
			else { continue }
			let construction = String(text[fallback.upperBound..<end].dropLast())
			reads[FurtherRoundRead(
				function: nameOfFunction(enclosing: start.lowerBound, in: text),
				constant: nameOfConstant(declaredBefore: start.lowerBound, in: text),
				field: field,
				call: String(text[builderCall.upperBound..<builderCallEnd].dropLast()),
				construction: construction,
			), default: 0] += 1
			let distance = text.distance(from: text.startIndex, to: start.lowerBound)
			text.replaceSubrange(start.lowerBound...end, with: construction)
			searchEnd = text.index(text.startIndex, offsetBy: distance)
		}
		return (text, reads)
	}

	/// The name of the last function that `text` declares before `index`, or an empty string where it declares none.
	private static func nameOfFunction(enclosing index: String.Index, in text: String) -> String {
		guard let function = text.range(of: "func ", options: .backwards, range: text.startIndex..<index) else { return "" }
		return String(text[function.upperBound..<index].prefix { $0 != "(" })
	}

	/// The name of the constant that `text` declares on the line of `index` before it, or `nil` where it declares none.
	private static func nameOfConstant(declaredBefore index: String.Index, in text: String) -> String? {
		let line = text[(text[..<index].lastIndex(of: "\n").map(text.index(after:)) ?? text.startIndex)..<index].drop { $0 == " " }
		guard line.hasPrefix("let ") else { return nil }
		return String(line.dropFirst(4).prefix { $0 != ":" && $0 != " " })
	}

	/// Where the brace that `openingBrace` opens closes in `text`, or `nil` where it does not.
	private static func closingBrace(of openingBrace: String.Index, in text: String) -> String.Index? {
		var depth = 0
		for index in text[openingBrace...].indices {
			switch text[index] {
			case "{":
				depth += 1
			case "}":
				depth -= 1
				guard depth > 0 else { return index }
			default:
				continue
			}
		}
		return nil
	}

	/// A local function that `GraphFuzzerRestoredHomes` put back: its name, the type it returns, the indentation of its
	/// declaration, its declaration's line range, and its text after the name.
	private struct LocalHome {
		let name: String
		let builtType: String
		let indentation: Int
		let lines: Range<Int>
		let signatureAndBody: [String]
	}

	private static func localHomes(in lines: [String]) -> [LocalHome] {
		var homes = [LocalHome]()
		for (index, line) in lines.enumerated() {
			let indentation = line.prefix { $0 == " " || $0 == "\t" }.count
			let declaration = line.dropFirst(indentation)
			guard declaration.hasPrefix("func __safeDI_"), declaration.hasSuffix(" {"), let open = declaration.firstIndex(of: "("), let arrow = declaration.range(of: " -> ", options: .backwards) else { continue }
			let closingLine = lines[(index + 1)...].firstIndex { $0.prefix { $0 == " " || $0 == "\t" }.count <= indentation } ?? lines.endIndex
			guard closingLine < lines.endIndex, lines[closingLine].dropFirst(indentation) == "}" else { continue }
			homes.append(LocalHome(
				name: String(declaration[declaration.index(declaration.startIndex, offsetBy: "func ".count)..<open]),
				builtType: String(declaration[arrow.upperBound...].dropLast(" {".count)),
				indentation: indentation,
				lines: index..<(closingLine + 1),
				signatureAndBody: [String(declaration[open...])] + lines[(index + 1)...closingLine],
			))
		}
		return homes
	}

	/// `contents` with each later home of one of `builtTypes` dropped where an earlier sibling (same indentation, no
	/// shallower line between them) has the same parameters and body, and the dropped home's calls in that body renamed.
	private static func mergingHomes(of builtTypes: Set<String>, in contents: String) -> String {
		var lines = contents.components(separatedBy: "\n")
		var merged = true
		while merged {
			merged = false
			let homes = localHomes(in: lines).filter { builtTypes.contains($0.builtType) }
			for (laterIndex, later) in homes.enumerated() {
				let isSibling = { (earlier: LocalHome) in
					earlier.indentation == later.indentation
						&& earlier.signatureAndBody == later.signatureAndBody
						&& !lines[earlier.lines.upperBound..<later.lines.lowerBound].contains { !$0.isEmpty && $0.prefix { $0 == " " || $0 == "\t" }.count < later.indentation }
				}
				guard let earlier = homes[..<laterIndex].first(where: isSibling) else { continue }
				let bodyStart = lines[..<earlier.lines.lowerBound].lastIndex { !$0.isEmpty && $0.prefix { $0 == " " || $0 == "\t" }.count < later.indentation } ?? 0
				let bodyEnd = lines[later.lines.upperBound...].firstIndex { !$0.isEmpty && $0.prefix { $0 == " " || $0 == "\t" }.count < later.indentation } ?? lines.endIndex
				lines.removeSubrange(later.lines)
				let removedCount = later.lines.count
				// A deeper function that declares a home of the dropped one's name calls its own throughout the body that
				// declares it.
				let shadowedBodies = localHomes(in: lines).filter { $0.name == later.name && $0.indentation > later.indentation && (bodyStart..<(bodyEnd - removedCount)).contains($0.lines.lowerBound) }.map { shadowing in
					let isShallower = { (line: String) in !line.isEmpty && line.prefix { $0 == " " || $0 == "\t" }.count < shadowing.indentation }
					return (lines[..<shadowing.lines.lowerBound].lastIndex(where: isShallower) ?? 0)..<(lines[shadowing.lines.upperBound...].firstIndex(where: isShallower) ?? lines.endIndex)
				}
				for index in bodyStart..<(bodyEnd - removedCount) where !shadowedBodies.contains(where: { $0.contains(index) }) {
					lines[index] = lines[index].replacingOccurrences(of: "(?<![A-Za-z0-9_])" + later.name + "\\(", with: earlier.name + "(", options: .regularExpression)
				}
				merged = true
				break
			}
		}
		return lines.joined(separator: "\n")
	}

	private static let blockSeparator = "\n#if DEBUG\n"

	private static func blocks(of contents: String) -> [String] {
		contents.components(separatedBy: blockSeparator)
	}

	private static func declaresConfiguration(_ block: String) -> Bool {
		block.contains("struct SafeDIMockConfiguration") && !block.contains("static func mock(")
	}

	private static func declaresHome(_ block: String) -> Bool {
		block.contains("static func __safeDI_mockBuilder(") && !block.contains("static func mock(") && !block.contains("struct SafeDIMockConfiguration")
	}

	private static func extendedTypeName(of block: String) -> String? {
		guard block.hasPrefix("extension ") else { return nil }
		return block.dropFirst("extension ".count).prefix { $0 != " " && $0 != "{" }.description
	}

	/// `contents`, a generated mock file, as the corpus run and the value-oracle run of one graph both generate it: without
	/// its configuration blocks (`removingConfigurations(from:)`), and reading a configuration's default-valued field as a
	/// value where a configuration that is `@Sendable`-typed calls its `@Sendable` autoclosure
	/// (`safeDIOverrides.ext.retryCount()`), or through a local a `@Sendable` function's caller reads it into
	/// (`let __safeDI_ext__ext_retryCount = safeDIOverrides.ext.retryCount`, then `__safeDI_ext__ext_retryCount()`; base
	/// corpus seed 1029), and a function's parameter that takes such a local as a value or a builder where a
	/// `@Sendable`-typed configuration makes it a `@Sendable` closure (`__safeDI_ext__ext_title: @escaping @Sendable () ->
	/// String`; base corpus seed 3043). A root's mock that builds a type inside a `Sendable` builder makes the type's configuration
	/// `@Sendable`-typed for every mock, so a drawn mock reads the same default through the autoclosure, and a drawn mock's
	/// `SafeDIOverrides` that holds that configuration keeps its fields in storage that is `Sendable`
	/// (`ConfigurationStorage`), so the storage is read without its conformance. A function that hands an autoclosure on
	/// calls it through a local of its own (`readingOverridesInPlace(in:)`).
	static func comparableWithAnotherRunsMocks(_ contents: String) -> String {
		var comparable = readingOverridesInPlace(in: removingConfigurations(from: contents))
			.replacingOccurrences(of: #"(safeDIOverrides(\.[A-Za-z0-9_]+)+)\(\)"#, with: "$1", options: .regularExpression)
			.replacingOccurrences(of: "private final class __safeDI_Storage: Sendable {", with: "private final class __safeDI_Storage {")
		for local in localsReadingOverrides(in: comparable) {
			comparable = comparable
				.replacingOccurrences(of: #"\b\#(local)\(\)"#, with: local, options: .regularExpression)
				.replacingOccurrences(of: #"\b\#(local): @escaping @Sendable \(\) -> "#, with: "\(local): ", options: .regularExpression)
				.replacingOccurrences(of: #"\b\#(local): \(@Sendable \("#, with: "\(local): ((", options: .regularExpression)
		}
		return comparable
	}

	/// `contents` with each local a function binds to a default of the overrides it is handed, to call it more than once
	/// (`let __safeDI_pollInterval__default = safeDIOverrides.pollInterval`), or to an override that the closure of a
	/// `Sendable` builder reads (`let __safeDI_lazyT6__overrides = safeDIOverrides.lazyT6`), read where the local was, and
	/// without the `return` of a function that has one statement left: a `@Sendable`-typed configuration's autoclosure is
	/// called where it is read, and such a configuration is captured whole (base corpus seeds 154, 172 and 496).
	private static func readingOverridesInPlace(in contents: String) -> String {
		guard let expression = try? NSRegularExpression(pattern: #"^( *)let (__safeDI_\w+__(?:default|overrides)) = (safeDIOverrides(?:\.\w+)+)$"#) else { return contents }
		var lines = contents.components(separatedBy: "\n")
		// From the last local to the first, so that one a nested function binds under an outer one's name is read first.
		for index in lines.indices.reversed() {
			let line = lines[index] as NSString
			guard let match = expression.firstMatch(in: lines[index], range: NSRange(location: 0, length: line.length)) else { continue }
			let indentation = line.substring(with: match.range(at: 1))
			let name = line.substring(with: match.range(at: 2))
			let read = line.substring(with: match.range(at: 3))
			lines.remove(at: index)
			let end = lines[index...].firstIndex { !$0.isEmpty && !$0.hasPrefix(indentation) } ?? lines.endIndex
			for use in index..<end {
				lines[use] = lines[use].replacingOccurrences(of: #"\b\#(name)\b"#, with: read, options: .regularExpression)
			}
			if index > 0, lines[index - 1].hasSuffix("{"), end == index + 1, lines[index].hasPrefix(indentation + "return ") {
				lines[index] = indentation + lines[index].dropFirst((indentation + "return ").count)
			}
		}
		return lines.joined(separator: "\n")
	}

	/// The names of the locals `contents` binds to a read of the mock's overrides (`let <name> = safeDIOverrides.<path>`).
	private static func localsReadingOverrides(in contents: String) -> [String] {
		guard let expression = try? NSRegularExpression(pattern: #"let ([A-Za-z0-9_]+) = safeDIOverrides(\.[A-Za-z0-9_]+)+\n"#) else { return [] }
		return expression.matches(in: contents, range: NSRange(contents.startIndex..., in: contents)).compactMap { match in
			Range(match.range(at: 1), in: contents).map { String(contents[$0]) }
		}
	}
}

// MARK: - Pins

/// What the base corpus's value oracle compared and skipped, which the long run reports per shard and pins over the
/// whole corpus: the compared root pairs and mirrored pairs, each as a count and as a set sum over `<seed>:<type>`, so
/// that a pair that drops out while another drops in still moves a pin; each mocked type compared with no mirror, by
/// reason; the compared pairs that show each shape; the drawn mock files that R6 finds alike only once its allowance
/// normalizes them (`GraphFuzzerValueOracleRun.drawnMockFileNamesMatchingOnlyAfterNormalization`); and, of the
/// compared graphs, the mirrored pairs whose mock takes sample values, the types whose `ForwardedProperties` have a
/// sample the describer calls their instantiators with, and the override oracle's pairs, as a count, as a set sum over
/// `<seed>:<type>:<label>`, and per field kind.
struct GraphFuzzerValueOracleCounts: Equatable {
	var rootPairCount = 0
	var rootPairsSum = GraphFuzzerSeedSetSum()
	var mirroredPairCount = 0
	var mirroredPairsSum = GraphFuzzerSeedSetSum()
	var skipCounts = [GraphFuzzerMirrorSkip: Int]()
	var shapeCounts = [GraphFuzzerValueOracleShape: Int]()
	var drawnMocksMatchingOnlyAfterNormalizationCount = 0
	/// The drawn mock files R6 passes only once a type's identical homes merge
	/// (`GraphFuzzerValueOracleRun.drawnMockFileNamesMatchingOnlyAfterMergingHomes`).
	var drawnMocksMatchingOnlyAfterMergingHomesCount = 0
	/// The drawn mock files R6 passes only once the places a mock enters are read as the mock alone would number them
	/// (`GraphFuzzerValueOracleRun.drawnMockFileNamesMatchingOnlyAfterReadingPlacesAsOneMocks`).
	var drawnMocksMatchingOnlyAfterReadingPlacesAsOneMocksCount = 0
	/// The drawn mock files R6 passes only once the overrides that a loop's further rounds read in the value-oracle run
	/// alone are left out (`GraphFuzzerValueOracleRun.drawnMockFileNamesMatchingOnlyAfterLeavingOutOverridesOfFurtherRounds`).
	var drawnMocksMatchingOnlyAfterLeavingOutOverridesOfFurtherRoundsCount = 0
	var mirroredPairsTakingSamplesCount = 0
	var forwardedPropertiesSampleCount = 0
	/// The compared pairs that hand a mock every value its tree receives only if available and nothing provides
	/// (`GraphFuzzerValueOraclePlan.mirrorsHandingOptionalValues`), as a count and as a set sum over
	/// `<seed>:<type>:<label>,…`.
	var optionalValuePairCount = 0
	var optionalValuePairsSum = GraphFuzzerSeedSetSum()
	var overridePairCount = 0
	var overridePairsSum = GraphFuzzerSeedSetSum()
	var overrideFieldKindCounts = [GraphFuzzerOverrideFieldKind: Int]()
	/// The every-depth override oracle's pairs (`GraphFuzzerValueOraclePlan.everyDepthOverrideProbes`), as a count and
	/// as a set sum over `<seed>:<type>:<path>,…`, the fields they set, and those of them inside a nested configuration.
	var everyDepthOverridePairCount = 0
	var everyDepthOverridePairsSum = GraphFuzzerSeedSetSum()
	var everyDepthOverrideFieldCount = 0
	var everyDepthOverrideNestedFieldCount = 0
	/// Those of the fields at or beneath an instantiator the pair calls.
	var everyDepthOverrideInstantiatedFieldCount = 0
	/// Those of the fields a lazy cycle may build once per lap, which are judged by the instance the mock holds.
	var everyDepthOverrideEveryLapFieldCount = 0
	/// The pairs that set every leaf field and leave each configuration its own builder.
	var everyDepthOverrideLeafPairCount = 0
	/// The compared pairs of a mock of a type built twice with differing pins against production's build of it
	/// (`GraphFuzzerValueOraclePlan.pinnedPlacePair`).
	var pinnedPlacePairCount = 0
	/// The compared pairs of a production build of a type built again through a second lazy cycle against the tree built
	/// by hand (`GraphFuzzerValueOraclePlan.nestedCyclePair`).
	var nestedCyclePairCount = 0

	/// Counts the skips and the drawn mock files R6 normalizes of a graph the value oracle inspected and, when its
	/// value-oracle graph was compared, its pairs and their shapes.
	mutating func add(_ valueOracle: GraphFuzzerValueOracleRun, isCompared: Bool) {
		let plan = valueOracle.plan
		for (_, skip) in plan.skips {
			skipCounts[skip, default: 0] += 1
		}
		drawnMocksMatchingOnlyAfterNormalizationCount += valueOracle.drawnMockFileNamesMatchingOnlyAfterNormalization.count
		drawnMocksMatchingOnlyAfterMergingHomesCount += valueOracle.drawnMockFileNamesMatchingOnlyAfterMergingHomes.count
		drawnMocksMatchingOnlyAfterReadingPlacesAsOneMocksCount += valueOracle.drawnMockFileNamesMatchingOnlyAfterReadingPlacesAsOneMocks.count
		drawnMocksMatchingOnlyAfterLeavingOutOverridesOfFurtherRoundsCount += valueOracle.drawnMockFileNamesMatchingOnlyAfterLeavingOutOverridesOfFurtherRounds.count
		guard isCompared else { return }
		for rootTypeName in plan.rootTypeNames {
			rootPairCount += 1
			rootPairsSum.add(member: "\(plan.fixture.seed):\(rootTypeName)")
		}
		for mirror in plan.mirrors {
			mirroredPairCount += 1
			mirroredPairsSum.add(member: "\(plan.fixture.seed):\(mirror.mockedTypeName)")
			if !mirror.mockArguments.isEmpty {
				mirroredPairsTakingSamplesCount += 1
			}
		}
		for mirror in plan.mirrorsHandingOptionalValues {
			optionalValuePairCount += 1
			optionalValuePairsSum.add(member: "\(plan.fixture.seed):\(mirror.mockedTypeName):\(mirror.optionalValueArguments.map { String($0.prefix { $0 != ":" }) }.joined(separator: ","))")
		}
		forwardedPropertiesSampleCount += plan.forwardedPropertiesSamples.count
		for (shape, count) in plan.shapeCounts {
			shapeCounts[shape, default: 0] += count
		}
		for probe in valueOracle.overrideProbes {
			overridePairCount += 1
			overridePairsSum.add(member: "\(plan.fixture.seed):\(probe.mockedTypeName):\(probe.label)")
			overrideFieldKindCounts[probe.fieldKind, default: 0] += 1
		}
		for probe in valueOracle.everyDepthOverrideProbes {
			everyDepthOverridePairCount += 1
			everyDepthOverridePairsSum.add(member: "\(plan.fixture.seed):\(probe.mockedTypeName):\(probe.paths.joined(separator: ","))")
			everyDepthOverrideFieldCount += probe.paths.count
			everyDepthOverrideNestedFieldCount += probe.nestedPaths.count
			everyDepthOverrideInstantiatedFieldCount += probe.instantiatedPaths.count
			everyDepthOverrideEveryLapFieldCount += probe.everyLapPaths.count
		}
		everyDepthOverrideLeafPairCount += valueOracle.leafOverrideProbes.count
		if plan.pinnedPlacePair != nil {
			pinnedPlacePairCount += 1
		}
		if plan.nestedCyclePair != nil {
			nestedCyclePairCount += 1
		}
	}

	/// The counts as one report field, `key=value` separated by commas, every key present: what
	/// `combine-graph-fuzzer-reports.py` adds up across shards, sums wrapping.
	var reportField: String {
		var fields = [
			"rootPairs=\(rootPairCount)",
			"rootPairsSum=0x\(String(rootPairsSum.value, radix: 16, uppercase: true))",
			"mirroredPairs=\(mirroredPairCount)",
			"mirroredPairsSum=0x\(String(mirroredPairsSum.value, radix: 16, uppercase: true))",
		]
		fields += GraphFuzzerMirrorSkip.allCases.map { "skip.\($0.rawValue)=\(skipCounts[$0, default: 0])" }
		fields += GraphFuzzerValueOracleShape.allCases.map { "shape.\($0.rawValue)=\(shapeCounts[$0, default: 0])" }
		fields.append("drawnMocksMatchingOnlyAfterNormalization=\(drawnMocksMatchingOnlyAfterNormalizationCount)")
		fields.append("drawnMocksMatchingOnlyAfterMergingHomes=\(drawnMocksMatchingOnlyAfterMergingHomesCount)")
		fields.append("drawnMocksMatchingOnlyAfterReadingPlacesAsOneMocks=\(drawnMocksMatchingOnlyAfterReadingPlacesAsOneMocksCount)")
		fields.append("drawnMocksMatchingOnlyAfterLeavingOutOverridesOfFurtherRounds=\(drawnMocksMatchingOnlyAfterLeavingOutOverridesOfFurtherRoundsCount)")
		fields.append("mirroredPairsTakingSamples=\(mirroredPairsTakingSamplesCount)")
		fields.append("forwardedPropertiesSamples=\(forwardedPropertiesSampleCount)")
		fields.append("optionalValuePairs=\(optionalValuePairCount)")
		fields.append("optionalValuePairsSum=0x\(String(optionalValuePairsSum.value, radix: 16, uppercase: true))")
		fields.append("overridePairs=\(overridePairCount)")
		fields.append("overridePairsSum=0x\(String(overridePairsSum.value, radix: 16, uppercase: true))")
		fields += GraphFuzzerOverrideFieldKind.allCases.map { "override.\($0.rawValue)=\(overrideFieldKindCounts[$0, default: 0])" }
		fields.append("everyDepthOverridePairs=\(everyDepthOverridePairCount)")
		fields.append("everyDepthOverridePairsSum=0x\(String(everyDepthOverridePairsSum.value, radix: 16, uppercase: true))")
		fields.append("everyDepthOverrideFields=\(everyDepthOverrideFieldCount)")
		fields.append("everyDepthOverrideNestedFields=\(everyDepthOverrideNestedFieldCount)")
		fields.append("everyDepthOverrideInstantiatedFields=\(everyDepthOverrideInstantiatedFieldCount)")
		fields.append("everyDepthOverrideEveryLapFields=\(everyDepthOverrideEveryLapFieldCount)")
		fields.append("everyDepthOverrideLeafPairs=\(everyDepthOverrideLeafPairCount)")
		fields.append("pinnedPlacePairs=\(pinnedPlacePairCount)")
		fields.append("nestedCyclePairs=\(nestedCyclePairCount)")
		return fields.joined(separator: ",")
	}

	static func == (lhs: GraphFuzzerValueOracleCounts, rhs: GraphFuzzerValueOracleCounts) -> Bool {
		lhs.reportField == rhs.reportField
	}
}
