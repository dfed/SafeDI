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

/// Stage D1's core walk: the mock of a root whose tree it lowers, from the root's finished generator and its children in
/// generation order. The walk writes each node's statements as it reaches the node and keeps no tree of nodes, and it
/// recurses through `async` functions, whose frames the task allocates, so a tree as deep as the module has types neither
/// overflows a thread's stack nor releases a chain of nested nodes.
extension ScopeGenerator {
	/// `code` with the plain form of the entered places' types, which the module declares once for every root, declared in
	/// `mock()` again where they stood before, just before the value with none entered, so the whole-text comparison with
	/// the walk reads the text the approved differences rewrite (entry 20). Made only where a test observes node records,
	/// once per mock root.
	static func codeDeclaringEnteredPlacesInMock(_ code: String, use: MockEnteredPlacesUse?) -> String {
		guard let use else { return code }
		let declaration = MockEnteredSlot.mockEnteredPlacesDeclaration(form: .plain, entersNearest: use.entersNearest, passes: use.passes, leavesOut: use.leavesOut, readsFieldBeforeNearest: use.readsFieldBeforeNearest, slotCount: use.slotCount)
		guard let enteredLine = declaration.last, let range = code.range(of: "\n\(TypeKeyBody.rootStatementIndentation)\(enteredLine)\n") else { return code }
		var withDeclaration = String(code[..<range.lowerBound])
		for line in declaration.dropLast() {
			withDeclaration.append("\n\(TypeKeyBody.rootStatementIndentation)\(line)")
		}
		withDeclaration.append(contentsOf: code[range.lowerBound...])
		return withDeclaration
	}

	/// The mock of `instantiable` whose tree's top-level nodes are `nodes`, in generation order, bound by `bindingLines`:
	/// its `SafeDIOverrides` where a node has an override, its members in the inline order of `inlineOrderedNodes`, and `mock()`, which takes `signature`'s parameters, the builders
	/// `builders` (each label and declaration, in label order, listed among the flat received parameters) and the overrides, binds each node and returns the type built from them.
	static func mockWithTree(of instantiable: Instantiable, signature: MockLowering.RootSignature, surface: MockLowering.RootSurface, bindingLines: [String], builders: [(label: String, declaration: String)], rootRenames: [String: [TypeDescription: String]], unavailableProperties: Set<Property>, instancesReadByValue: Set<Property>, context: MockContext, returnsFromBindingLines: Bool = false) -> String {
		let indent = standardIndent
		let bodyIndent = "\(indent)\(indent)"
		let typeName = instantiable.concreteInstantiable.asSource
		let mockAttributesPrefix = instantiable.mockAttributes.isEmpty ? "" : "\(instantiable.mockAttributes) "
		// A mock that takes nothing and binds nothing is one call of the type's construction.
		guard surface.hasNodes || !signature.parameters.isEmpty || !signature.onlyIfAvailableOverrides.isEmpty || !builders.isEmpty else { return mockWithoutTree(of: instantiable, context: context, passingNilTo: unavailableProperties) }
		var lines = ["extension \(typeName) {"]
		let overridesFields = surface.overridesFields
		// The builders `mock()` takes, listed among the flat received parameters by label.
		var parameterLines = signature.parameterLines(indent: bodyIndent, builders: builders)
		if !overridesFields.isEmpty || !signature.onlyIfAvailableOverrides.isEmpty {
			lines.append(contentsOf: overridesStruct(of: overridesFields, onlyIfAvailableOverrides: signature.onlyIfAvailableOverrides, sendableConfigurationTypeNames: context.sendableConfigurationTypeNames, indent: indent))
			lines.append("")
			parameterLines.append("\(bodyIndent)\(ReservedName.mockOverridesParameterName): \(ReservedName.mockOverridesTypeName) = .init()")
		} else if surface.buildsPropertyNode {
			// A tree whose nodes have no override, such as a call of a mock that takes no overrides and
			// offers no override closure, still declares its `SafeDIOverrides`, empty.
			lines.append("\(indent)/// Overrides for the mock dependency tree.")
			lines.append("\(indent)struct \(ReservedName.mockOverridesTypeName) {")
			lines.append("\(indent)\(standardIndent)init() {}")
			lines.append("\(indent)}")
			lines.append("")
			parameterLines.append("\(bodyIndent)\(ReservedName.mockOverridesParameterName): \(ReservedName.mockOverridesTypeName) = .init()")
		}
		lines.append(contentsOf: signature.sharedValueDocumentationLines(indent: indent))
		lines.append("\(indent)\(mockAttributesPrefix)static func mock(")
		lines.append(parameterLines.joined(separator: ",\n"))
		// The type the mocked type's hand-written mock returns.
		lines.append("\(indent)) -> \(MockLowering.rootReturnType(of: instantiable)) {")
		lines.append(contentsOf: bindingLines)
		// A `mock()` that is one call of its type's home returns what that call builds (`MockHomes.ownHomeCall(of:fields:indent:)`).
		guard !returnsFromBindingLines else {
			lines.append("\(indent)}")
			lines.append("}")
			return MockLowering.joinedLines(Self.wrappingInMockCondition(lines, context: context))
		}
		// The mocked type built with its hand-written mock where it has one.
		let argumentList = MockLowering.rootConstructionInitializer(of: instantiable).map { initializer in
			MockLowering.rootArgumentList(of: initializer, given: instantiable.dependencies, renames: rootRenames, passingNilTo: unavailableProperties, readingInstancesOf: instancesReadByValue)
		} ?? Instantiable.incorrectlyConfiguredComment
		let construction = MockLowering.rootConstruction(of: instantiable, argumentList: argumentList)
		lines.append("\(bodyIndent)return \(construction)")
		lines.append("\(indent)}")
		lines.append("}")
		return MockLowering.joinedLines(Self.wrappingInMockCondition(lines, context: context))
	}

	/// `lines` inside the mock's conditional compilation where it has one.
	private static func wrappingInMockCondition(_ lines: [String], context: MockContext) -> [String] {
		guard let mockConditionalCompilation = context.mockConditionalCompilation else { return lines }
		return ["#if \(mockConditionalCompilation)"] + lines + ["#endif"]
	}

	/// The mock's `SafeDIOverrides`: the member that configures each node, in generation order.
	private static func overridesStruct(of fields: [MockLowering.OverridesField], onlyIfAvailableOverrides: [OnlyIfAvailableOverride], sendableConfigurationTypeNames: Set<String>, indent: String) -> [String] {
		let innerIndent = "\(indent)\(standardIndent)"
		let memberIndent = "\(innerIndent)\(standardIndent)"
		var lines = [
			"\(indent)/// Overrides for the mock dependency tree.",
			"\(indent)struct \(ReservedName.mockOverridesTypeName) {",
		]
		let storage = ConfigurationStorage(fields: fields.map { field in
			ConfigurationStorage.Field(
				name: field.name,
				typeSource: field.typeSource,
				parameterTypeSource: field.typeSource,
				accessPrefix: "",
				documentation: nil,
				isProvenSendable: field.isProvenSendable(amongConfigurationsTypedSendable: sendableConfigurationTypeNames),
			)
		})
		lines.append("\(innerIndent)init(")
		var initParameters = zip(storage.fields, fields).map { storageField, field in
			"\(memberIndent)\(storageField.name.spelledAsAssigningParameter(labeled: storageField.name)): \(storageField.typeSource) = \(field.defaultValue)"
		}
		// Each override of what the mock receives only if available, after the storage's fields and
		// stored beside the storage (`generateSafeDIOverridesStruct`).
		for override in onlyIfAvailableOverrides {
			initParameters.append("\(memberIndent)\(override.name.spelledAsAssigningParameter(labeled: override.name)): \(override.typeDescription.asSource) = nil")
		}
		lines.append(initParameters.joined(separator: ",\n"))
		lines.append("\(innerIndent)) {")
		if !storage.fields.isEmpty {
			lines.append(contentsOf: storage.initialization(to: storage.fields.map(\.name.spelledAsAssigningParameterName), indent: memberIndent))
		}
		for override in onlyIfAvailableOverrides {
			lines.append("\(memberIndent)self.\(override.name) = \(override.name.spelledAsAssigningParameterName)")
		}
		lines.append("\(innerIndent)}")
		lines.append("")
		lines.append(contentsOf: storage.readers(indent: innerIndent))
		for override in onlyIfAvailableOverrides {
			lines.append("\(innerIndent)let \(override.name.spelledAsMemberDeclarationName): \(override.typeDescription.asSource)")
		}
		if !storage.fields.isEmpty {
			lines.append("")
			lines.append(contentsOf: storage.declarations(indent: innerIndent))
		}
		lines.append("\(indent)}")
		return lines
	}
}

extension MockLowering {
	/// A node of a mock's tree that builds its type with its initializer, from the values its children, the nodes built
	/// before it in scope and, for an `Instantiator`, the values it forwards bind: as a constant, or in an `Instantiator`.
	struct ConstantNode {
		let property: Property
		/// The name the node is bound under: its label, or a name apart from a sibling's of that label.
		let bindingName: String
		/// The concrete type the node builds.
		let instantiable: Instantiable
		/// Whether the node builds children or binds aliases, which its builder function declares.
		let hasChildren: Bool
		/// The receives of the node's type its builder function binds again under their labels, from the names each is
		/// handed.
		let receiverBindings: [(property: Property, name: String)]
		/// Whether the node builds its type in a wrapper, which is handed `forwardedProperties`.
		let isWrapped: Bool
		/// Whether the node wraps what it builds in its property's type (`erasedToConcreteExistential: true`).
		let isErased: Bool
		/// Whether the node builds a type other than its property's, which its binding then spells (`fulfilledByType:`).
		let isFulfilledByAnotherType: Bool
		// A node built with its type's hand-written mock.
		/// Whether the node is built with its type's hand-written mock rather than its initializer.
		let usesMockInitializer: Bool
		/// The properties the type forwards, by label.
		let forwardedProperties: [Property]
		/// The names the constructions of the node's subtree declare `@escaping`, which its builder function's parameters
		/// spell so.
		let typesDeclaredEscaping: Set<TypeDescription>
		// What the construction is handed, a lazy wrapper's instance included, and whether the node
		// is built in a `@Sendable` builder function of its own or inside one.
		/// The labels and values of the construction's arguments, in the initializer's order.
		// Read again inside a `@Sendable` builder function the node starts the extraction of.
		var arguments: [(label: String, value: String)]
		/// Whether the node's builder function is `@Sendable`.
		let buildsInSendableFunction: Bool
		/// Whether the node is built in or as a `@Sendable` builder function, so its override closure is `@Sendable`.
		let requiresSendable: Bool
		// The fields of the node's configuration for its construction's default-valued parameters.
		/// The fields of the node's configuration for its construction's default-valued parameters, in the order it takes them.
		let defaultFields: [DefaultField]
		/// Whether the node's children are configured in a configuration of its own, which holds its builder too.
		var hasConfiguration = false
		// The parameters a lazy cycle closing on the node's builder function needs, and what the
		// node's binding passes them (`MockLowering+CycleParameters.swift`).
		/// The parameters of the builder function a lazy cycle closing on it needs, after the forwarded properties.
		var cycleParameters = [Property]()
		/// The arguments the node's binding passes `cycleParameters`.
		var cycleParameterArguments = [String]()
		// A public mock binds a node it promotes from its caller's value, when passed one.
		/// The parameter of a public mock that holds the value its caller passed for the node, which the node's binding reads
		/// first (`ScopeGenerator.passing(_:orBuilding:)`).
		var promotedParameterName: String?
		// The `@Sendable` autoclosure parameters of the values the node's type instantiates that the
		// mock cannot build, each bound in its builder function from the local `mock()` reads it into.
		// Also the places it instantiates that a builder of `mock()` builds.
		/// The `@Sendable` autoclosure parameters and builders whose values the node's builder function binds.
		var sendableAutoclosureBindings = [ScopeGenerator.SendableAutoclosureParameter]()
		// A place of another module's public mock built inline.
		/// The builder `mock()` takes that the node reads where it is a place of another module's public mock the tree builds
		/// inline, with the read of its override outside its builder function.
		var inlinePlace: InlinePlace?

		/// The node, configured in a configuration of its own where `children` hold a node that builds its type or its
		/// construction takes a default-valued parameter.
		func configured(byChildren children: [TreeNode]) -> ConstantNode {
			var node = self
			node.hasConfiguration = children.contains(where: \.isPropertyNode) || !defaultFields.isEmpty
			return node
		}

		/// The member of the enclosing overrides that configures the node: its configuration, or an optional builder closure.
		var overridesField: OverridesField {
			// A node built in or as a `@Sendable` builder function takes a `@Sendable` override, which
			// is `Sendable`, as is a configuration `@Sendable`-typed.
			hasConfiguration
				? OverridesField(name: bindingName, typeSource: configurationTypeName, defaultValue: ".init()", sendability: .whenConfigurationIsTypedSendable(instantiable.concreteInstantiable.asSource))
				: OverridesField(name: bindingName, typeSource: "(\(requiresSendable ? "@Sendable " : "")\(builderClosureType))?", defaultValue: "nil", sendability: requiresSendable ? .always : .never)
		}

		/// The type of the closure that overrides how the node is built, handed the values its initializer takes.
		var builderClosureType: String {
			"\(BuilderParameters.attributesPrefix(MockBuilderIsolation.attributes(of: instantiable)))(\(builderParameterTypes)) -> \(property.typeDescription.asInstantiatedTypeSpelledAsDeclared.asSource)"
		}

		/// The types of the values the node's override is handed, joined: one per argument its construction is passed, which
		/// leaves out a parameter left to its default (`ScopeGenerator.MockConstruction.callSiteArguments`).
		private var builderParameterTypes: String {
			MockLowering.BuilderParameters(of: instantiable, usesMockInitializer: usesMockInitializer).spelled
		}

		/// The configuration that configures the node's children and the node.
		var configurationTypeName: String {
			"\(instantiable.concreteInstantiable.asSource).SafeDIMockConfiguration"
		}

		/// The arguments the node's override is handed: its initializer's, by name.
		private var builderArguments: String {
			arguments.map(\.value).joined(separator: ", ")
		}

		/// How the node is built without an override.
		private var construction: String {
			let typeName = instantiable.concreteInstantiable.asSource
			// An argument the initializer takes unlabeled is passed by position, as `defaultBuilderCall` passes it.
			let argumentList = arguments.map { $0.label == "_" ? $0.value : "\($0.label): \($0.value)" }.joined(separator: ", ")
			let unerasedConstruction = if usesMockInitializer {
				"\(typeName).\(instantiable.customMockName ?? InstantiableVisitor.mockMethodName)(\(argumentList))"
			} else if instantiable.declarationType.isExtension {
				"\(typeName).\(InstantiableVisitor.instantiateMethodName)(\(argumentList))"
			} else {
				"\(typeName)(\(argumentList))"
			}
			return isErased ? "\(erasedTypeSource)(\(unerasedConstruction))" : unerasedConstruction
		}

		/// The type an erased node wraps what it builds in: the type its property instantiates, which is the property's type
		/// without the optionality of one instantiated only if available, or the type a wrapper builds, as production wraps it.
		private var erasedTypeSource: String {
			property.typeDescription.asInstantiatedTypeSpelledAsDeclared.asSource
		}

		// The name the node's level renames its builder function to, apart from an enclosing function
		// a cycle-closing node beneath refers to.
		/// The name of the node's builder function where its level renames it, else `nil`.
		var renamedFunctionName: String?

		/// The name of the node's builder function.
		var functionName: String {
			renamedFunctionName ?? MockLowering.builderFunctionName(boundAs: bindingName)
		}

		/// The statement that binds a constant node with no children, whose override `overrideRead` reads.
		func constantBindingLine(overrideRead nodePath: String?, indent: String) -> String {
			// Only the `if` expression that reads an override needs the property's type, which its two branches share.
			// A child the mock promotes for an optional receive, such as a value a called public mock
			// builds when passed `nil`, is bound as the value it builds.
			let annotation = isFulfilledByAnotherType && !isErased && nodePath != nil ? ": \(property.typeDescription.asInstantiatedTypeSpelledAsDeclared.asSource)" : ""
			return "\(indent)let \(bindingName)\(annotation) = \(passingPromotedValue(orBuilding: readingInlinePlaceBuilder(constructionReading(override: nodePath, builderCall: "\(ReservedName.configurationBuilderPropertyName)(\(builderArguments))"), override: nodePath)))"
		}

		/// `construction`, read after the value the public mock's caller passed for the node where it promotes the node.
		func passingPromotedValue(orBuilding construction: String) -> String {
			promotedParameterName.map { ScopeGenerator.passing($0, orBuilding: construction) } ?? construction
		}

		/// The node's construction, preceded by a read of its override at `overridePath` that `builderCall` calls, or alone
		/// where it reads no override.
		private func constructionReading(override overridePath: String?, builderCall: String) -> String {
			guard let overridePath else { return construction }
			let builder = ReservedName.configurationBuilderPropertyName
			return "if let \(builder) = \(overridePath) { \(builderCall) } else { \(construction) }"
		}

		/// `construction`, a constant's, read after the builder `mock()` takes where the node is a place of another module's
		/// public mock built inline and no override at `overridePath` is set (`HoleBuilder.inlinePlaceValue`). A wrapper reads
		/// the builder where it is made (`promotedBindingLines`).
		private func readingInlinePlaceBuilder(_ construction: String, override overridePath: String?) -> String {
			guard let inlinePlace, !isWrapped else { return construction }
			return inlinePlace.builder.inlinePlaceValue(construction: construction, overrideExpression: overridePath)
		}

		/// The first line of the node's builder function, whose children's statements follow it.
		func builderFunctionDeclarationLine(indent: String) -> String {
			let builtType = property.typeDescription.asInstantiatedTypeSpelledAsDeclared.asSource
			let parameters = forwardedProperties.map { "\($0.label): \($0.typeDescription.asFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping).asSource)" }
			let decorator = ScopeGenerator.localFunctionPrefix(isSendable: buildsInSendableFunction)
			var parameterList = parameters.joined(separator: ", ")
			if !cycleParameters.isEmpty {
				parameterList += (parameterList.isEmpty ? "" : ", ") + cycleParameters.initializerFunctionParametersSource(amongTypesDeclaredEscaping: typesDeclaredEscaping)
			}
			return "\(indent)\(decorator)func \(functionName)(\(parameterList)) -> \(builtType) {"
		}

		/// The statements that begin the node's builder function, before its children's: each receive named apart bound
		/// again under its label.
		func receiverBindingLines(indent: String) -> [String] {
			let bodyIndent = "\(indent)\(ScopeGenerator.standardIndent)"
			return receiverBindings.map { "\(bodyIndent)let \($0.property.label): \($0.property.typeDescription.asSource) = \($0.name)" }
				// Then the value of each `@Sendable` autoclosure parameter it instantiates.
				+ sendableAutoclosureBindings.map { "\(bodyIndent)\($0.binding)" }
		}

		/// The lines that end the node's builder function, after its children's statements, and bind the node, whose
		/// overrides are at `nodePath`.
		func builderFunctionEndLines(overrideRead overridePath: String?, indent: String) -> [String] {
			let builder = ReservedName.configurationBuilderPropertyName
			let bodyIndent = "\(indent)\(ScopeGenerator.standardIndent)"
			// A constant's builder function always returns its construction (`BuilderBody`).
			let returnPrefix = hasChildren || !receiverBindings.isEmpty || !sendableAutoclosureBindings.isEmpty || !isWrapped ? "return " : ""
			// A configuration's builder returns the concrete type, which an erased node wraps as its construction does.
			let builderCall = isErased && hasConfiguration ? "\(erasedTypeSource)(\(builder)(\(builderArguments)))" : "\(builder)(\(builderArguments))"
			var lines = ["\(bodyIndent)\(returnPrefix)\(readingInlinePlaceBuilder(constructionReading(override: overridePath, builderCall: builderCall), override: overridePath))"]
			lines.append("\(indent)}")
			lines.append(contentsOf: promotedBindingLines(indent: indent))
			return lines
		}

		/// The statements that bind the node from its builder function, after the value the public mock's caller passed for it
		/// where it promotes the node.
		func promotedBindingLines(indent: String) -> [String] {
			guard let promotedParameterName else {
				if let inlinePlace, isWrapped {
					return inlinePlace.wrapperBindingLines(of: property.typeDescription, named: bindingName, handing: functionName, forwardedProperties: forwardedProperties, cycleParameterArguments: cycleParameterArguments, indent: indent)
				}
				return MockLowering.bindingLines(of: property, boundAs: bindingName, callingFunctionNamed: functionName, forwardedProperties: forwardedProperties, cycleParameterArguments: cycleParameterArguments, indent: indent)
			}
			guard property.propertyType.isConstant else {
				return [MockLowering.promotedWrapperBindingLine(of: property.typeDescription, named: bindingName, passing: promotedParameterName, handing: functionName, forwardedProperties: forwardedProperties, cycleParameterArguments: cycleParameterArguments, indent: indent)]
			}
			return ["\(indent)let \(bindingName): \(property.typeDescription.asInstantiatedTypeSpelledAsDeclared.asSource) = \(ScopeGenerator.passing(promotedParameterName, orBuilding: "\(functionName)(\(cycleParameterArguments.joined(separator: ", ")))"))"]
		}
	}

	/// `lines` joined by newlines, in storage sized once for all of them: a mock's code can run to megabytes, which
	/// `joined(separator:)` grows into by copying.
	static func joinedLines(_ lines: [String]) -> String {
		var code = ""
		code.reserveCapacity(lines.reduce(lines.count) { $0 + $1.utf8.count })
		for (index, line) in lines.enumerated() {
			if index > 0 {
				code.append("\n")
			}
			code.append(line)
		}
		return code
	}

	/// A node of a mock's tree: one that builds its type, an alias of a value bound before it, or a call of another module's
	/// public mock. Indirect, so that the walk's many copies of a node, in its parent's children and in the records, share
	/// one box rather than copying every field of a `ConstantNode`.
	indirect enum TreeNode {
		case built(ConstantNode)
		case alias(AliasBinding)
		// A call of another module's public mock (`MockLowering+PublicMocks.swift`).
		case publicMockCall(PublicMockCallNode)
		/// A node that closes a cycle, bound as `bindingName`: it calls the builder function of the node around it that it
		/// repeats, which builds `concreteType`.
		case cycleClosing(Property, bindingName: String, concreteType: TypeDescription)

		var property: Property {
			switch self {
			case let .built(node): node.property
			case let .alias(alias): alias.property
			case let .publicMockCall(call): call.property
			case let .cycleClosing(property, _, _): property
			}
		}

		/// Whether the node builds a property, which gives its parent a configuration of its own,
		/// whether or not that configuration has a field for it.
		var isPropertyNode: Bool {
			switch self {
			case .built, .publicMockCall, .cycleClosing: true
			case .alias: false
			}
		}

		/// The member of the enclosing overrides that configures the node, if any.
		var overridesField: OverridesField? {
			switch self {
			case let .built(node): node.overridesField
			case .alias: nil
			case let .publicMockCall(call): call.overridesField
			// A node that closes a cycle is configured by the configuration of the type it repeats.
			case let .cycleClosing(_, bindingName, concreteType): MockLowering.cycleClosingOverridesField(boundAs: bindingName, concreteType: concreteType)
			}
		}

		/// The concrete type the node builds, whose edge from its parent `cycleEdges` can prune; `nil` for a node that
		/// builds none of its own.
		var concreteType: TypeDescription? {
			switch self {
			case let .built(node): node.instantiable.concreteInstantiable
			case let .cycleClosing(_, _, concreteType): concreteType
			case .alias, .publicMockCall: nil
			}
		}
	}

	/// A member of a mock's overrides, or of a configuration, that configures one node: its name, type and default.
	struct OverridesField {
		let name: String
		let typeSource: String
		let defaultValue: String
		let sendability: Sendability

		/// What proves the member `Sendable`.
		enum Sendability {
			/// A `@Sendable` closure.
			case always
			/// A value SafeDI does not prove `Sendable`.
			case never
			/// The configuration of the named type, `Sendable` where it is `@Sendable`-typed.
			case whenConfigurationIsTypedSendable(String)
		}

		/// Whether SafeDI proves the member `Sendable`, given the types whose configurations are `@Sendable`-typed.
		func isProvenSendable(amongConfigurationsTypedSendable typeNames: Set<String>) -> Bool {
			switch sendability {
			case .always: true
			case .never: false
			case let .whenConfigurationIsTypedSendable(typeName): typeNames.contains(typeName)
			}
		}
	}

	/// An alias a type of the tree declares, bound from a value bound before it under its own label.
	struct AliasBinding {
		let property: Property
		/// The name the alias is bound under: its label, or a name apart at the mock root's level.
		let bindingName: String
		let fulfillingProperty: Property
		/// The name the fulfilling property is read under: its label, or the name it is handed.
		let fulfillingName: String
		let isErased: Bool
		/// Whether the alias is `onlyIfAvailable`, so an erased alias maps over its fulfilling value.
		let isOnlyIfAvailable: Bool
		/// Whether the alias is only if available of a property unavailable where it is bound, so it is bound to `nil`.
		let isBoundToNil: Bool
		/// The `@Received` declaration an alias's binding names in a comment, `Type.label`; `nil` for a binding that is no
		/// alias of a declaration.
		let declarationReference: String?

		/// The statement that binds the alias, which refers to its declaration as the production tree's does.
		func bindingLines(indent: String) -> String {
			let boundProperty = Property(label: bindingName, typeDescription: property.typeDescription)
			return GeneratedCodeText.indentingNonEmptyLines(
				of: ScopeGenerator.referencingDeclaration(
					of: isBoundToNil
						? "let \(boundProperty.asSource) = nil"
						: ScopeGenerator.aliasDeclaration(
							of: boundProperty,
							fulfilledBy: fulfillingName,
							ofType: fulfillingProperty.typeDescription,
							erasedToConcreteExistential: isErased,
							fulfillingValueMayBeOptional: isOnlyIfAvailable,
						),
					by: declarationReference,
				),
				by: indent,
			)
		}
	}

	/// The key a node of `property`, built as `instantiable`, repeats a node around it by: the property and the concrete
	/// type, so a node reads no override of its own where both repeat an ancestor's.
	static func cycleNodeKey(of property: Property, builtAs instantiable: Instantiable) -> String {
		"\(property.typeDescription.asInstantiatedType.asSource) fulfilled by \(instantiable.concreteInstantiable.asSource)"
	}

	/// The statements that bind `property` from the builder function `functionName`, which takes `forwardedProperties`: a
	/// constant called, or an instantiator handed the function.
	static func bindingLines(of property: Property, boundAs bindingName: String, callingFunctionNamed functionName: String, forwardedProperties: [Property], cycleParameterArguments: [String] = [], indent: String) -> [String] {
		// The binding of each wrapper kind (`MockLowering+Wrappers.swift`).
		if property.propertyType.isConstant {
			// A promoted child is bound as the value it builds, as `constantBindingLine` binds it.
			["\(indent)let \(bindingName): \(property.typeDescription.asInstantiatedTypeSpelledAsDeclared.asSource) = \(functionName)(\(cycleParameterArguments.joined(separator: ", ")))"]
		} else {
			// A mock binds a node it promotes for an optional receive to a value that is not optional, so a wrapper is
			// spelled unwrapped where it is made.
			wrapperBindingLines(of: property.typeDescription, named: bindingName, handing: functionName, forwardedProperties: forwardedProperties, cycleParameterArguments: cycleParameterArguments, indent: indent)
		}
	}

	/// The statement that binds a wrapper a public mock promotes, `typeDescription`, as `bindingName`: the caller's own,
	/// passed as `promotedParameterName`, where it passed one, and otherwise made around the builder function `functionName`,
	/// which takes `forwardedProperties`, as `wrapperBindingLines` makes it.
	static func promotedWrapperBindingLine(
		of typeDescription: TypeDescription,
		named bindingName: String,
		passing promotedParameterName: String,
		handing functionName: String,
		forwardedProperties: [Property],
		cycleParameterArguments: [String] = [],
		indent: String,
	) -> String {
		let unwrappedType = typeDescription.unwrapped
		let binding = unwrappedType.isConstructedByAnnotation ? "\(bindingName): \(unwrappedType.asSource)" : bindingName
		let wrapperType = unwrappedType.spelledForConstruction
		let arguments = forwardedProperties.map {
			forwardedProperties.count > 1
				? "\($0.label.spelledAsArgumentLabel): $0.\($0.label)"
				: "\($0.label.spelledAsArgumentLabel): $0"
		} + cycleParameterArguments
		let construction = if arguments.isEmpty {
			"\(wrapperType)(\(functionName))"
		} else {
			"\(wrapperType) {\n\(indent)\(ScopeGenerator.standardIndent)\(functionName)(\(arguments.joined(separator: ", ")))\n\(indent)}"
		}
		return "\(indent)let \(binding) = \(ScopeGenerator.passing(promotedParameterName, orBuilding: construction))"
	}

	/// The name of the builder function of a node bound as `bindingName`.
	/// The arguments the mocked type's construction `initializer` is handed for `dependencies`: each dependency's label, or
	/// the name the mock root's level binds it apart under, by its label and type (`renames`).
	// A dependency among `instancesReadByValue` is passed its wrapper's instance.
	static func rootArgumentList(of initializer: Initializer, given dependencies: [Dependency], renames: [String: [TypeDescription: String]], passingNilTo unavailableProperties: Set<Property>, readingInstancesOf instancesReadByValue: Set<Property> = []) -> String {
		var parts = [String]()
		for argument in initializer.arguments {
			// An argument takes the dependency of its label, whatever its type.
			if let dependency = MockLowering.dependency(passedTo: argument, among: dependencies) {
				// A receive only if available nothing above provides is passed `nil`, as production passes it.
				guard dependency.source != .received(onlyIfAvailable: true) || !unavailableProperties.contains(dependency.property) else {
					parts.append("\(argument.label.spelledAsArgumentLabel): nil")
					continue
				}
				guard !instancesReadByValue.contains(dependency.property) else {
					// Through the wrapper's name where the root's level names it apart, as
					// `generateReturnArgumentList` reads `disambiguatedLazilyInstantiatedBinding`.
					let wrapperName = renames[argument.innerLabel].flatMap { wrapperRename(ofInstanceOfType: dependency.property.typeDescription.unwrapped, among: $0) } ?? argument.innerLabel
					parts.append("\(argument.label.spelledAsArgumentLabel): \(wrapperName).\(Dependency.lazilyInstantiatedInstancePropertyName)")
					continue
				}
				parts.append("\(argument.label.spelledAsArgumentLabel): \(renames[argument.innerLabel]?[dependency.property.typeDescription] ?? argument.innerLabel)")
			} else if argument.hasDefaultValue, !argument.isLeftToItsDefault {
				// An `@autoclosure` parameter of `mock()` is passed its call.
				let parameterValue = argument.typeDescription.strippingEscaping.autoclosureValueType == nil ? argument.label : "\(argument.label)()"
				parts.append("\(argument.label.spelledAsArgumentLabel): \(parameterValue)")
			}
		}
		return parts.joined(separator: ", ")
	}

	/// The lazy wrapper kinds in the order a read of an instance takes them where a mock binds a wrapper of each kind
	/// around one label's instance: inside a `@Sendable` function the `SendableLazilyInstantiated`, which the function may
	/// capture, first, and elsewhere the `LazilyInstantiated`, as `ScopeGenerator.nonSendableWrapperCaptures` resolves the
	/// read.
	static func lazyWrapperTypeNames(insideSendableFunction: Bool) -> [String] {
		insideSendableFunction
			? [Dependency.sendableLazilyInstantiatedType, Dependency.lazilyInstantiatedType]
			: [Dependency.lazilyInstantiatedType, Dependency.sendableLazilyInstantiatedType]
	}

	/// The name `names` gives the `LazilyInstantiated` or `SendableLazilyInstantiated` of `instanceType`, as
	/// `ScopeGenerator.disambiguatedLazilyInstantiatedBinding` finds it, for a read outside every `@Sendable` function.
	private static func wrapperRename(ofInstanceOfType instanceType: TypeDescription, among names: [TypeDescription: String]) -> String? {
		lazyWrapperTypeNames(insideSendableFunction: false)
			.lazy
			.compactMap { names[TypeDescription.simple(name: $0, generics: [instanceType])] }
			.first
	}

	/// The local `mock()` reads its `@Sendable` autoclosure parameter named `name` into, before any builder function.
	static func sendableAutoclosureLocalName(of name: String) -> String {
		"\(ReservedName.builderFunctionNamePrefix)\(name)".spelledAsJoinedIdentifier
	}

	static func builderFunctionName(boundAs bindingName: String) -> String {
		"\(ReservedName.builderFunctionNamePrefix)\(bindingName)".spelledAsJoinedIdentifier
	}

	/// Routes the receives of `properties`, dependencies a type instantiates that the mock cannot build, to the parameters of
	/// `mock()` they are named apart under, in `renames`, which a declaration of theirs has pruned (`routingReceives`).
	static func routeReceives(of properties: [Property], toParametersNamed parameterNames: [String: [TypeDescription: String]], in renames: inout [String: [TypeDescription: String]]) {
		for property in properties {
			if let parameterName = parameterNames[property.label]?[property.typeDescription] {
				renames[property.label, default: [:]][property.typeDescription] = parameterName
			}
		}
	}

	/// `renames` without the names that `declarations`, a builder function's children and parameters, hide: a receive of a
	/// declaration's label in its form, or its optional form, reads that declaration, as
	/// `ScopeGenerator.removingRenames(hiddenByDeclarationsOf:parameters:from:)` prunes the emitter's map.
	static func removingRenames(hiddenBy declarations: [Property], from renames: [String: [TypeDescription: String]]) -> [String: [TypeDescription: String]] {
		guard !renames.isEmpty else { return renames }
		var renames = renames
		for declaration in declarations where renames[declaration.label] != nil {
			renames[declaration.label]?[declaration.typeDescription] = nil
			renames[declaration.label]?[.optional(declaration.typeDescription)] = nil
			// A lazy wrapper's declaration is the nearest of its instance too, so it hides the rename of the other wrapper
			// kind around that instance.
			if let instance = declaration.asUnwrappedProperty.asLazilyInstantiatedInstanceProperty {
				for wrapperName in [Dependency.lazilyInstantiatedType, Dependency.sendableLazilyInstantiatedType] {
					let wrapper = TypeDescription.simple(name: wrapperName, generics: [instance.typeDescription])
					renames[declaration.label]?[wrapper] = nil
					renames[declaration.label]?[.optional(wrapper)] = nil
				}
			}
			if renames[declaration.label]?.isEmpty == true {
				renames[declaration.label] = nil
			}
		}
		return renames
	}
}

extension MockLowering.ConfigurationRecord {
	/// The configuration `node`, which `children` build beneath, is configured by.
	// Each child's field as the core's `SafeDIOverrides` spells it.
	init(of node: MockLowering.ConstantNode, children: [MockLowering.TreeNode]) {
		self.init(
			concreteType: node.instantiable.concreteInstantiable,
			usesMockInitializer: node.usesMockInitializer,
			// A child's field is the one the overrides hold for a node at the root: its override, its configuration, or the
			// overrides of the public mock it calls.
			// A built child's field is spelled where a configuration is generated from the record.
			// A configuration `@Sendable`-typed takes each child's override `@Sendable` (`ScopeGenerator.configurationField`).
			childFieldSources: children.compactMap { child in
				switch child {
				case let .built(childNode):
					return .built(bindingName: childNode.bindingName, hasConfiguration: childNode.hasConfiguration, requiresSendable: childNode.requiresSendable, concreteType: childNode.instantiable.concreteInstantiable, builderParameters: MockLowering.BuilderParameters(of: childNode.instantiable, usesMockInitializer: childNode.usesMockInitializer), propertyType: childNode.property.typeDescription)
				case .alias:
					return nil
				// A node that closes a cycle is configured by the configuration of the type it repeats.
				case let .cycleClosing(_, bindingName, concreteType):
					let field = MockLowering.cycleClosingOverridesField(boundAs: bindingName, concreteType: concreteType)
					return .spelled(ChildField(name: field.name, typeSource: field.typeSource, defaultValue: field.defaultValue, sendableForm: .init(typeSource: field.typeSource, defaultValue: field.defaultValue, configuredTypeName: concreteType.asSource)))
				// A call's member in a configuration `@Sendable`-typed is a `@Sendable` closure
				// (`publicMockOverridesMember(sendable:)`).
				case let .publicMockCall(call):
					return call.overridesField.map { field in
						.spelled(ChildField(name: field.name, typeSource: field.typeSource, defaultValue: field.defaultValue, sendableForm: call.sendableConfigurationFieldForm))
					}
				}
			},
			builderParameters: MockLowering.BuilderParameters(of: node.instantiable, usesMockInitializer: node.usesMockInitializer),
			defaultFields: node.defaultFields,
		)
	}
}

extension MockLowering {
	/// The parameters of a node's construction that the closure overriding how the node is built is handed: every argument
	/// of its construction initializer but one left to its default that no dependency names. It holds the two arrays it
	/// reads rather than the node's `Instantiable`, so a configuration record copies two references, not a declaration.
	struct BuilderParameters: Sendable, Equatable {
		init(of instantiable: Instantiable, usesMockInitializer: Bool) {
			arguments = (usesMockInitializer ? instantiable.mockInitializer : instantiable.initializer)?.arguments ?? []
			dependencies = instantiable.dependencies
			sendsArguments = instantiable.declarationType == .actorType && !usesMockInitializer
			isolation = MockBuilderIsolation.attributes(of: instantiable)
		}

		/// The closure type of a builder handed these parameters and returning `returnType`: spelled with the type's
		/// `mockAttributes`, as its `mock()` is, so that a closure a caller writes for it is isolated as the type's own
		/// construction is, `@Sendable` or not.
		func closureType(returning returnType: String) -> String {
			"\(Self.attributesPrefix(isolation))(\(spelled)) -> \(returnType)"
		}

		/// `attributes`, a type's `mockAttributes`, followed by a space, or nothing where it spells none.
		static func attributesPrefix(_ attributes: String) -> String {
			attributes.isEmpty ? "" : "\(attributes) "
		}

		/// The parameters' types, spelled as the closure's parameter list.
		var spelled: String {
			let dependencyLabels = Set(dependencies.map(\.property.label))
			return arguments.filter { !$0.isLeftToItsDefault || dependencyLabels.contains($0.innerLabel) }.map { argument in
				let parameter = (argument.typeDescription.strippingEscaping.autoclosureValueType ?? argument.typeDescription)
					.asFunctionParameter(amongTypesDeclaredEscaping: [])
					.asSource
				return sendsArguments ? "sending \(parameter)" : parameter
			}.joined(separator: ", ")
		}

		private let arguments: [Initializer.Argument]
		private let dependencies: [Dependency]
		/// Whether the closure hands each value to an actor's initializer, which takes it into the actor's isolation: Swift 6
		/// lets a closure send only a parameter declared `sending`, so an override written as `{ worker in Store(worker: worker) }`
		/// compiles only so. Each value the mock hands it is a local nothing else holds.
		private let sendsArguments: Bool
		/// The type's `mockAttributes`, which the builder's closure type spells.
		private let isolation: String
	}
}

extension MockLowering {
	/// `bindingNamesPassedByName` with the name of each wrapper in `lazilyInstantiatedNames` a received dependency among
	/// `dependencies` reads, which the node is passed by name (`ScopeGenerator.dependencyArgument`).
	static func passingWrappersByName(_ lazilyInstantiatedNames: [String: [TypeDescription: String]], to dependencies: [Dependency], besides bindingNamesPassedByName: [String: String]) -> [String: String] {
		guard !lazilyInstantiatedNames.isEmpty else { return bindingNamesPassedByName }
		var bindingNamesPassedByName = bindingNamesPassedByName
		for dependency in dependencies where dependency.source.isReceived {
			guard let name = lazilyInstantiatedNames[dependency.property.label]?[dependency.property.typeDescription] else { continue }
			bindingNamesPassedByName[dependency.property.label] = name
		}
		return bindingNamesPassedByName
	}
}

/// The attributes a builder closure type of a mock spells, so that a closure a caller writes for the builder, such as a
/// preview's, runs in the isolation the user spelled: the built type's `mockAttributes`, where either
/// - every generated function in the module that calls the builder spells those attributes too, or
/// - the construction the builder replaces, the initializer, `instantiate(…)` or hand-written mock a mock calls where no
///   builder is given, spells them too: every place that calls the builder calls that construction synchronously where
///   it is `nil`, so a builder isolated as the construction is callable wherever the construction is. Of the attributes
///   only those are spelled that both the initializer and the hand-written mock spell, where the type has both, since
///   the type's one configuration serves every place that builds it.
/// None otherwise, as before. A closure a caller passes in has no generated caller, so it never counts against this.
/// SafeDI reads isolation from `mockAttributes` and the attributes a construction spells only, never from a type's
/// declaration, a superclass or a protocol: a caller isolated only by inheritance counts as spelling nothing.
///
/// The functions that call a type's builder are the `mock()` of each mock root whose tree builds the type, which spells
/// the root's `mockAttributes`, and the local functions inside it, which take its isolation, except a `@Sendable`
/// function, which is `nonisolated`, and a public mock's or a seam's construction functions, which spell their
/// construction's attributes. So every generated caller spells the type's `mockAttributes` where every mock root of the
/// module that reaches it through `@Instantiated` dependencies spells them, and no `Sendable` wrapper, public mock or seam
/// reaches it. Reaching is read from the module's declarations, which reach at least what any tree builds: a type some
/// declaration reaches but no tree builds can lose its attributes, never gain wrong ones.
///
/// Only an attribute a closure type takes is spelled: none with arguments, such as `@available(…)`, and none of the
/// declaration attributes `declarationOnlyAttributes` lists.
enum MockBuilderIsolation {
	/// The attributes each builder closure type of a concrete type spells, for the module whose mocks are being generated
	/// (`builderAttributes(among:additionalMocksToGenerate:)`), holding only types whose
	/// builders spell some; empty outside mock generation.
	@TaskLocal static var builderAttributesByType = [TypeDescription: String]()

	/// The attributes a builder closure type of `instantiable`'s type spells. Most types spell no `mockAttributes`, so
	/// those read nothing more.
	static func attributes(of instantiable: Instantiable) -> String {
		guard !instantiable.mockAttributes.isEmpty else { return "" }
		return builderAttributesByType[instantiable.concreteInstantiable] ?? ""
	}

	/// The attributes of `attributes`, a `mockAttributes` as the user spelled it, that a closure type can spell, each as
	/// written and in their order: read from its syntax, those without an argument clause whose name
	/// `declarationOnlyAttributes` does not list.
	static func closureAttributes(of attributes: String) -> [String] {
		guard !attributes.isEmpty else { return [] }
		return attributeSyntaxes(of: attributes)
			.filter { $0.arguments == nil && !declarationOnlyAttributes.contains($0.attributeName.trimmedDescription) }
			.map(\.trimmedDescription)
	}

	/// The attributes `attributes` spells, read as the attributes of a declaration, which a declaration's spelled
	/// attributes and modifiers (`Initializer.spelledAttributes`) and a `mockAttributes` both are.
	static func attributeSyntaxes(of attributes: String) -> [AttributeSyntax] {
		Parser.parse(source: "\(attributes) func declaration() {}").statements
			.compactMap { $0.item.as(FunctionDeclSyntax.self) }
			.flatMap(\.attributes)
			.compactMap { $0.as(AttributeSyntax.self) }
	}

	/// The compiler's attributes without arguments that a declaration takes and a closure type does not.
	static let declarationOnlyAttributes: Set<String> = ["discardableResult", "inlinable", "usableFromInline", "objc", "nonobjc", "preconcurrency", "_disfavoredOverload", "warn_unqualified_access", "_spi", "backDeployed", "available"]

	/// The attributes the builders of the module's types spell, by concrete type, for the types whose builders spell some:
	/// all of a type's closure attributes where every generated caller spells them, else those that each of its
	/// constructions spells too, its initializer or `instantiate(…)` and its hand-written mock, since the type's one
	/// configuration serves every place that builds it, whichever construction that place calls. `instantiables` is the
	/// module's by the types they fulfill; each declaration is read from its entry for its own concrete type, which only it
	/// fulfills, since a second declaration fulfilling a type is rejected before mocks are generated, so no other entry's
	/// declaration stands for it. The mock roots are the types that generate a mock, other modules' too, which can only
	/// leave a builder plain, and those `additionalMocksToGenerate` names.
	///
	/// Linear in what the mock roots reach, times the few distinct attribute spellings of the mock roots, and it walks
	/// nothing where no declaration spells a closure attribute in its `mockAttributes`, or every one that does has
	/// constructions that spell them all. `stepCount` counts each type the walks take up and each edge they follow, so a
	/// test can check that the pass grows no faster than the graph.
	static func builderAttributes(among instantiables: [TypeDescription: Instantiable], additionalMocksToGenerate: Set<String>) -> (builderAttributesByType: [TypeDescription: String], stepCount: Int) {
		var closureAttributesByType = [TypeDescription: [String]]()
		for (type, instantiable) in instantiables where !instantiable.mockAttributes.isEmpty && type == instantiable.concreteInstantiable {
			let attributes = closureAttributes(of: instantiable.mockAttributes)
			if !attributes.isEmpty {
				closureAttributesByType[type] = attributes
			}
		}
		var builderAttributesByType = [TypeDescription: String]()
		// The types whose constructions do not spell every attribute, which only their generated callers can isolate.
		var typesAwaitingCallers = [TypeDescription: String]()
		for (type, attributes) in closureAttributesByType {
			let instantiable = instantiables[type]
			let spelledByEach = [instantiable?.initializer, instantiable?.mockInitializer]
				.compactMap { $0.map { Set(attributeSyntaxes(of: $0.spelledAttributes ?? "").map(\.trimmedDescription)) } }
			let spelledByConstructions = spelledByEach.isEmpty ? [] : attributes.filter { attribute in spelledByEach.allSatisfy { $0.contains(attribute) } }
			if !spelledByConstructions.isEmpty {
				builderAttributesByType[type] = spelledByConstructions.joined(separator: " ")
			}
			if spelledByConstructions != attributes {
				typesAwaitingCallers[type] = attributes.joined(separator: " ")
			}
		}
		guard !typesAwaitingCallers.isEmpty else { return (builderAttributesByType, 0) }
		var stepCount = 0

		// Each reached type's `@Instantiated` children, with whether a `Sendable` wrapper builds the child, read once.
		var childrenByType = [TypeDescription: [(type: TypeDescription, isSendable: Bool)]]()
		func children(of type: TypeDescription) -> [(type: TypeDescription, isSendable: Bool)] {
			if let children = childrenByType[type] {
				return children
			} else {
				let children = (instantiables[type]?.dependencies ?? []).compactMap { dependency -> (type: TypeDescription, isSendable: Bool)? in
					guard case .instantiated = dependency.source, let child = instantiables[dependency.asInstantiatedType] else { return nil }
					return (type: child.concreteInstantiable, isSendable: dependency.property.propertyType.isSendable)
				}
				childrenByType[type] = children
				return children
			}
		}
		// The attributes of the mock roots that reach each type, each spelling carried down once per type.
		var callerAttributesByType = [TypeDescription: Set<String>]()
		var reached = [(type: TypeDescription, attributes: String)]()
		for (type, instantiable) in instantiables where type == instantiable.concreteInstantiable {
			if instantiable.generatesMock || additionalMocksToGenerate.contains(type.asSource) {
				reached.append((type: type, attributes: closureAttributes(of: instantiable.mockAttributes).joined(separator: " ")))
			}
		}
		while let (type, attributes) = reached.popLast() {
			stepCount += 1
			guard callerAttributesByType[type, default: []].insert(attributes).inserted else { continue }
			reached += children(of: type).map { (type: $0.type, attributes: attributes) }
		}
		// What a `Sendable` wrapper, a public mock or a seam reaches among the reached types, whose generated callers do
		// not take the mock roots' isolation.
		var excluded = Set<TypeDescription>()
		var pending = [TypeDescription]()
		for type in callerAttributesByType.keys {
			if let instantiable = instantiables[type], instantiable.generateMock == .public || instantiable.generatesDependencyTree {
				pending.append(type)
			}
			for child in children(of: type) where child.isSendable {
				pending.append(child.type)
			}
		}
		while let type = pending.popLast() {
			stepCount += 1
			guard excluded.insert(type).inserted else { continue }
			pending += children(of: type).map(\.type)
		}
		for (type, attributes) in typesAwaitingCallers where !excluded.contains(type) && callerAttributesByType[type] == [attributes] {
			builderAttributesByType[type] = attributes
		}
		return (builderAttributesByType, stepCount)
	}
}
