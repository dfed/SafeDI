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

import SwiftDiagnostics
import SwiftSyntax

public final class InstantiableVisitor: SyntaxVisitor {
	// MARK: Initialization

	/// - Parameters:
	///   - declarationType: The kind of declaration this visitor walks.
	///   - parentType: The type enclosing the walked declaration, if any.
	///   - enclosingTypeAccess: The access of each type declaration enclosing the walked declaration in its file,
	///     outermost first.
	///   - enclosingExtensionAccess: The access of the extension enclosing the walked declaration, if one does.
	///   - conditionalCompilation: How `#if` blocks among the declaration's members are scanned. The macro scans every clause because the compiler has already selected the active one; SafeDITool evaluates them.
	///   - sourceLocationConverter: A converter for the tree being walked. When provided, the declaration and each dependency record where they begin.
	public init(
		declarationType: DeclarationType,
		parentType: TypeDescription? = nil,
		enclosingTypeAccess: [AccessDeclaration] = [],
		enclosingExtensionAccess: AccessDeclaration? = nil,
		conditionalCompilation: ConditionalCompilationHandling = .scanAllClauses,
		sourceLocationConverter: SourceLocationConverter? = nil,
	) {
		self.declarationType = declarationType
		self.parentType = parentType
		self.enclosingTypeAccess = enclosingTypeAccess
		self.enclosingExtensionAccess = enclosingExtensionAccess
		self.conditionalCompilation = conditionalCompilation
		self.sourceLocationConverter = sourceLocationConverter
		super.init(viewMode: .sourceAccurate)
	}

	// MARK: SyntaxVisitor

	public override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
		guard declarationType.isTypeDefinition,
		      node.modifiers.staticModifier == nil
		else {
			return .skipChildren
		}
		// Check attributes and extract dependency source.
		let dependencySources = node.attributes.dependencySources
		if dependencySources.count > 1 {
			diagnostics.append(Diagnostic(
				node: node.attributes,
				error: FixableInstantiableError.dependencyHasTooManyAttributes,
				changes: [
					.replace(
						oldNode: Syntax(node.attributes),
						newNode: Syntax(dependencySources[0].attribute),
					),
				],
			))
		}
		guard case let (dependencySource, dependencyAttribute)? = dependencySources.first else {
			// This dependency is not part of the DI system.
			// If this variable declaration is missing a binding and is non-optional, we need a custom initializer.
			let patterns = node
				.bindings
				.filter {
					$0.accessorBlock == nil
						&& !$0.isOptionalOrInitialized
				}
				.map(\.pattern)
			uninitializedNonOptionalPropertyNames += patterns
				.compactMap(IdentifierPatternSyntax.init)
				.map(\.identifier.text)
				+ patterns
				.compactMap(TuplePatternSyntax.init)
				.map(\.trimmedDescription)
			return .skipChildren
		}

		// An alias's fulfilling property is named in generated code, where it is assigned to the alias.
		if let fulfilledByDependencyNamed = dependencyAttribute.fulfilledByDependencyNamed,
		   let fulfillingPropertyName = dependencyAttribute.fulfillingPropertyName
		{
			if let reservation = ReservedName(reserving: fulfillingPropertyName) {
				diagnose(fulfillingPropertyName, reservedAs: reservation, at: fulfilledByDependencyNamed)
			}
			diagnoseNameEncodedDifferently(fulfillingPropertyName, at: fulfilledByDependencyNamed)
		}

		// A fix-it rewrites the whole attribute, so its range is recorded only when there are no arguments to discard.
		let bareAttributeRange: Dependency.SourceRange? = if dependencyAttribute.arguments == nil {
			sourceRange(of: dependencyAttribute)
		} else {
			nil
		}

		// Check the bindings.
		for binding in node.bindings {
			// Check that each variable has no initializer.
			if let initializer = binding.initializer {
				var bindingWithoutInitializer = binding
				bindingWithoutInitializer.initializer = nil
				diagnostics.append(Diagnostic(
					node: node,
					error: FixableInstantiableError.dependencyHasInitializer(
						propertyName: binding.pattern.trimmedDescription,
						initializer: initializer.trimmedDescription,
					),
					changes: [
						.replace(
							oldNode: Syntax(binding),
							newNode: Syntax(bindingWithoutInitializer),
						),
					],
				))
			}

			if let identifier = IdentifierPatternSyntax(binding.pattern)?.identifier,
			   let type = binding.typeAnnotation?.type
			{
				if let reservation = ReservedName(reserving: identifier.text) {
					diagnose(identifier.text, reservedAs: reservation, at: identifier)
				}
				diagnoseNameEncodedDifferently(identifier.text, at: identifier)
				if enclosingConditionalCompilationBlockCount > 0 {
					dependencyLabelsInsideConditionalBlocks.append(identifier.text.spelledAsIdentifier)
				}
				diagnoseOpaqueDependencyType(type)
				dependencies.append(
					Dependency(
						property: Property(
							label: identifier.text.spelledAsIdentifier,
							typeDescription: type.typeDescription,
						),
						source: dependencySource,
						declarationLocation: declarationLocation(of: node),
						identifierRange: sourceRange(of: identifier),
						typeAnnotationRange: sourceRange(of: type),
						bareAttributeRange: bareAttributeRange,
					),
				)
			}
		}

		return .skipChildren
	}

	public override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
		guard declarationType.isTypeDefinition else {
			return .skipChildren
		}
		let initializer = Initializer(node, sourceLocationConverter: sourceLocationConverter)
		initializers.append(initializer)
		initializerSyntaxes.append(node)
		diagnoseNamesEncodedDifferently(amongParametersOf: node.signature.parameterClause.parameters)
		// Inside an `#if` block the initializer was recorded with its block's every clause.
		if enclosingConditionalCompilationBlockCount == 0 {
			initializersInEveryClause.append(initializer)
		}
		return .skipChildren
	}

	public override func visitPost(_: IfConfigDeclSyntax) {
		enclosingConditionalCompilationBlockCount -= 1
	}

	public override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
		visitDecl(node)
	}

	public override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
		visitDecl(node)
	}

	public override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
		visitDecl(node)
	}

	public override func visit(_: TypeAliasDeclSyntax) -> SyntaxVisitorContinueKind {
		.skipChildren
	}

	public override func visit(_: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
		.skipChildren
	}

	public override func visit(_ node: IfConfigDeclSyntax) -> SyntaxVisitorContinueKind {
		// The initializers of every clause of an outermost member block, whichever clause the evaluator selects: the
		// generated initializer of a seam is unconditional, so one it would redeclare in any clause is a
		// redeclaration, and scan's cache may keep what this visitor reports under other conditions.
		if enclosingConditionalCompilationBlockCount == 0, declarationType.isTypeDefinition {
			var blocksToScan = [node]
			while let block = blocksToScan.popLast() {
				for clause in block.clauses {
					guard let members = clause.elements?.as(MemberBlockItemListSyntax.self) else { continue }
					for member in members {
						if let initializer = member.decl.as(InitializerDeclSyntax.self) {
							initializersInEveryClause.append(Initializer(initializer, sourceLocationConverter: sourceLocationConverter))
						} else if let nestedBlock = member.decl.as(IfConfigDeclSyntax.self) {
							blocksToScan.append(nestedBlock)
						}
					}
				}
			}
		}
		enclosingConditionalCompilationBlockCount += 1
		if case let .evaluate(evaluator) = conditionalCompilation {
			// Members of a declaration without `@Instantiable` are never scanned, so nothing inside matters.
			let content: SafeDIContent = if let instantiableConstruction {
				node.safeDIContent(in: .members(.init(
					construction: instantiableConstruction,
					isMockOnly: mockOnly,
					customMockName: customMockName,
				)))
			} else {
				.none
			}
			let scannable = evaluator.scannableClauses(in: node, guarding: content)
			activeIfConfigClauses.formUnion(scannable.clauses.map(\.id))
			conditionalCompilationDecisions.append(contentsOf: scannable.decisions)
			// Members that SafeDI does not scan for change nothing this visitor reports to SafeDITool,
			// which is also why no decision about them is asserted.
			if content != .none {
				consultedCompilationConditions.formUnion(scannable.consultedConditions)
			}
		}
		return .visitChildren
	}

	public override func visit(_ node: IfConfigClauseSyntax) -> SyntaxVisitorContinueKind {
		switch conditionalCompilation {
		case .scanAllClauses:
			.visitChildren
		case .evaluate:
			if activeIfConfigClauses.contains(node.id) {
				.visitChildren
			} else {
				recordDependencyLabels(inUnselectedClause: node)
			}
		}
	}

	/// Records, in `dependencyLabelsInUnselectedClauses`, the label of each dependency property that `clause`, a clause
	/// the evaluator did not select, declares, there or in any clause of a block nested in it, with the clause, and skips
	/// its children. An extension's dependencies are its `instantiate(…)` method's parameters, and the macro rejects an
	/// extension with one such method in each clause, so only a type declaration records any.
	private func recordDependencyLabels(inUnselectedClause clause: IfConfigClauseSyntax) -> SyntaxVisitorContinueKind {
		guard instantiableConstruction != nil, let members = clause.elements?.as(MemberBlockItemListSyntax.self) else {
			return .skipChildren
		}
		let clauseSpelling = [clause.poundKeyword.text, clause.condition?.trimmedDescription].compactMap(\.self).joined(separator: " ")
		var labels = [(label: String, isDeclaredDirectlyInClause: Bool)]()
		func recordLabels(declaredBy members: MemberBlockItemListSyntax, isDirectlyInClause: Bool) {
			for member in members {
				if let variable = member.decl.as(VariableDeclSyntax.self),
				   declarationType.isTypeDefinition,
				   variable.modifiers.staticModifier == nil,
				   !variable.attributes.dependencySources.isEmpty
				{
					for case let identifier? in variable.bindings.map({ IdentifierPatternSyntax($0.pattern)?.identifier }) {
						labels.append((identifier.text.spelledAsIdentifier, isDirectlyInClause))
					}
				} else if let nestedBlock = member.decl.as(IfConfigDeclSyntax.self) {
					for nestedMembers in nestedBlock.clauses.compactMap({ $0.elements?.as(MemberBlockItemListSyntax.self) }) {
						recordLabels(declaredBy: nestedMembers, isDirectlyInClause: false)
					}
				}
			}
		}
		recordLabels(declaredBy: members, isDirectlyInClause: true)
		for (label, isDeclaredDirectlyInClause) in labels where !dependencyLabelsInUnselectedClauses.contains(where: { $0.label == label }) {
			dependencyLabelsInUnselectedClauses.append(Instantiable.DependencyLabelInUnselectedClause(
				label: label,
				clause: clauseSpelling,
				clauseLocation: declarationLocation(of: clause),
				isDeclaredDirectlyInClause: isDeclaredDirectlyInClause,
			))
		}
		return .skipChildren
	}

	public override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
		instantiableType = node.extendedType.typeDescription
		instantiableDeclarationLocation = declarationLocation(of: node)
		instantiableAccess = node.modifiers.access(introducedBy: node.extensionKeyword, sourceLocationConverter: sourceLocationConverter)
		if let instantiableMacro = node.attributes.instantiableMacro {
			instantiableConstruction = .instantiateMethod
			processAttributes(node.attributes, on: instantiableMacro)
		}

		return .visitChildren
	}

	public override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
		// Detect existing static/class func mock(...) methods.
		// When customMockName is set, detect by that name; otherwise detect "mock".
		let mockMethodName = customMockName ?? Self.mockMethodName
		let isStaticOrClass = node.modifiers.contains(where: { $0.name.tokenKind == .keyword(.static) || $0.name.tokenKind == .keyword(.class) })
		if node.name.text == mockMethodName, isStaticOrClass {
			diagnoseNamesEncodedDifferently(amongParametersOf: node.signature.parameterClause.parameters)
			if mockFunctionSyntax != nil {
				// Already found one mock() method — this is a duplicate.
				duplicateMockFunctionSyntaxes.append(node)
			} else {
				mockInitializer = Initializer(node, sourceLocationConverter: sourceLocationConverter)
				mockReturnType = node.signature.returnClause?.type.typeDescription
				mockDeclarationLocation = declarationLocation(of: node)
				mockDeclarationAccess = instantiableAccess
				mockFunctionSyntax = node
			}
		}
		// When customMockName is set, also detect a literal "mock" method — it would
		// conflict with the generated mock().
		if customMockName != nil, node.name.text == Self.mockMethodName, isStaticOrClass {
			conflictingMockFunctionSyntax = node
		}

		guard declarationType.isExtension else {
			return .skipChildren
		}
		guard node.name.text == Self.instantiateMethodName else {
			// We don't care about this method.
			return .skipChildren
		}

		if let returnClause = node.signature.returnClause,
		   returnClause.type.typeDescription.strippingGenerics != instantiableType?.strippingGenerics,
		   let instantiableType
		{
			var modifiedSignature = node.signature
			modifiedSignature.returnClause = ReturnClauseSyntax(
				arrow: .arrowToken(
					leadingTrivia: returnClause.arrow.leadingTrivia,
					trailingTrivia: returnClause.arrow.trailingTrivia,
				),
				type: IdentifierTypeSyntax(
					leadingTrivia: node.signature.leadingTrivia,
					name: .identifier(instantiableType.strippingGenerics.asSource),
					trailingTrivia: node.signature.trailingTrivia,
				),
			)
			diagnostics.append(Diagnostic(
				node: node,
				error: FixableInstantiableError.incorrectReturnType(typeName: instantiableType.strippingGenerics.asSource),
				changes: [
					.replace(
						oldNode: Syntax(node.signature),
						newNode: Syntax(modifiedSignature),
					),
				],
			))
		}

		let initializer = Initializer(node, sourceLocationConverter: sourceLocationConverter)
		if let instantiableType = node.signature.returnClause?.type.typeDescription {
			// Each parameter without a default value is a dependency named by its inner name. Its argument label
			// binds nothing. A parameter with a default value is not a dependency, as for an initializer: the
			// generated call leaves it out, so its default applies, and a generated mock offers it as an override.
			let dependencyParameters = zip(initializer.arguments, node.signature.parameterClause.parameters).filter { argument, _ in
				!argument.hasDefaultValue
			}
			for (_, parameter) in dependencyParameters {
				let name = parameter.secondName ?? parameter.firstName
				if name.tokenKind == .wildcard {
					diagnoseUnnamedDependency(parameter, among: node.signature.parameterClause.parameters)
				} else if let reservation = ReservedName(reserving: name.text) {
					diagnose(name.text, reservedAs: reservation, at: name)
				}
				diagnoseOpaqueDependencyType(parameter.type)
			}
			diagnoseNamesEncodedDifferently(amongParametersOf: node.signature.parameterClause.parameters)
			let dependencies = dependencyParameters.map { argument, parameter in
				Dependency(
					// `@escaping` is how a parameter is declared, not part of the type it receives.
					property: Property(label: argument.innerLabel, typeDescription: argument.typeDescription.strippingEscaping),
					source: .received(onlyIfAvailable: false),
					declarationLocation: declarationLocation(of: parameter),
					// The dependency's label is the inner name, so that is the token a rename fix-it replaces.
					identifierRange: sourceRange(of: parameter.secondName ?? parameter.firstName),
					typeAnnotationRange: sourceRange(of: parameter.type),
				)
			}
			extensionInstantiables.append(.init(
				instantiableType: instantiableType,
				isRoot: false,
				initializer: initializer,
				additionalInstantiables: additionalInstantiables,
				dependencies: dependencies,
				declarationType: .extensionType,
				access: instantiableAccess,
				enclosingTypeAccess: enclosingTypeAccess,
				enclosingExtensionAccess: enclosingExtensionAccess,
				generatedInitializerAttributes: generatedInitializerAttributes,
				mockAttributes: mockAttributes,
				generateMock: generateMock,
				mockGenerationArgumentRange: mockGenerationArgumentRange,
				mockOnly: mockOnly,
				mockInitializer: mockInitializer,
				mockReturnType: mockReturnType,
				customMockName: customMockName,
				mockDeclarationLocation: mockDeclarationLocation,
				mockDeclarationAccess: mockDeclarationAccess,
				declarationLocation: instantiableDeclarationLocation,
			))
			instantiateFunctions.append(InstantiateFunction(syntax: node, initializer: initializer, dependencies: dependencies))
		}

		if node.modifiers.staticModifier == nil {
			var modifiedNode = node
			let staticModifier = DeclModifierSyntax(name: .keyword(.static), trailingTrivia: .space)
			if node.modifiers.isEmpty {
				// The modifier takes the place of the keyword it precedes.
				modifiedNode.modifiers = [staticModifier.with(\.leadingTrivia, node.funcKeyword.leadingTrivia)]
				modifiedNode.funcKeyword.leadingTrivia = []
			} else {
				modifiedNode.modifiers.append(staticModifier)
			}
			diagnostics.append(Diagnostic(
				node: node,
				error: FixableInstantiableError.instantiateMethodNotStatic,
				changes: [
					.replace(
						oldNode: Syntax(node),
						newNode: Syntax(modifiedNode),
					),
				],
			))
		}
		// Any other access can suit the code that calls the method; SafeDITool checks that code, which it generates.
		if let (modifiedNode, accessLevel) = node.removingPrivateOrFilePrivateModifier(keyword: \.funcKeyword) {
			diagnostics.append(Diagnostic(
				node: node,
				error: FixableInstantiableError.privateOrFilePrivateInstantiateMethod(accessLevel),
				changes: [
					.replace(
						oldNode: Syntax(node),
						newNode: Syntax(modifiedNode),
					),
				],
			))
		}
		if initializer.isAsync || initializer.doesThrow {
			var modifiedSignature = node.signature
			modifiedSignature.effectSpecifiers = nil
			diagnostics.append(Diagnostic(
				node: node,
				error: FixableInstantiableError.disallowedEffectSpecifiers,
				changes: [
					.replace(
						oldNode: Syntax(node.signature),
						newNode: Syntax(modifiedSignature),
					),
				],
			))
		}
		if initializer.hasGenericParameter {
			var modifiedNode = node
			modifiedNode.genericParameterClause = nil
			diagnostics.append(Diagnostic(
				node: node,
				error: FixableInstantiableError.disallowedGenericParameter,
				changes: [
					.replace(
						oldNode: Syntax(node),
						newNode: Syntax(modifiedNode),
					),
				],
			))
		}
		if initializer.hasGenericWhereClause {
			var modifiedNode = node
			modifiedNode.genericWhereClause = nil
			diagnostics.append(Diagnostic(
				node: node,
				error: FixableInstantiableError.disallowedGenericWhereClause,
				changes: [
					.replace(
						oldNode: Syntax(node),
						newNode: Syntax(modifiedNode),
					),
				],
			))
		}

		return .skipChildren
	}

	// MARK: Public

	public private(set) var isRoot = false
	/// Whether the declaration spells `generateDependencyTree: true`, as `isRoot` records `isRoot: true`. The macro
	/// rejects the argument on an extension, and an extension's `Instantiable` never carries it, as it never carries
	/// `isRoot`.
	public private(set) var generatesDependencyTree = false
	public private(set) var dependencies = [Dependency]()
	/// Whether two names SafeDI matches by name look the same but are encoded differently, which `diagnostics` reports.
	public private(set) var hasNamesEncodedDifferently = false
	public private(set) var initializers = [Initializer]()
	/// The declaration of each of `initializers`, at the same position. Two initializers can be equal – the same
	/// signature in two clauses of an `#if` block – so a declaration is found by position, never by value.
	public private(set) var initializerSyntaxes = [InitializerDeclSyntax]()
	/// The declaration's initializers in every clause of every member `#if` block, with those outside any block,
	/// whatever the evaluator selects, scanned when the outermost block is entered: those outside every block and
	/// each outermost block's clauses in source order, then its nested blocks from a stack, so sibling nested blocks
	/// in reverse source order.
	private var initializersInEveryClause = [Initializer]()
	/// How many `#if` blocks enclose the node being visited.
	private var enclosingConditionalCompilationBlockCount = 0
	public private(set) var instantiableType: TypeDescription?
	public private(set) var additionalInstantiables: [TypeDescription]?
	public private(set) var generatedInitializerAttributes = ""
	public private(set) var mockAttributes = ""
	public private(set) var generateMock: MockGeneration = .none
	/// The range of the `generateMock:` argument's value, when the declaration spells one.
	public private(set) var mockGenerationArgumentRange: Dependency.SourceRange?
	public private(set) var mockOnly: Bool = false
	public private(set) var customMockName: String?
	public private(set) var mockInitializer: Initializer?
	public private(set) var mockReturnType: TypeDescription?
	public private(set) var mockFunctionSyntax: FunctionDeclSyntax?
	/// Where `mockFunctionSyntax` begins, recorded when the declaration is visited with a converter.
	public private(set) var mockDeclarationLocation: Dependency.DeclarationLocation?
	/// The access of the declaration that declares `mockFunctionSyntax`, recorded when the mock method is visited.
	public private(set) var mockDeclarationAccess: AccessDeclaration?
	public private(set) var duplicateMockFunctionSyntaxes = [FunctionDeclSyntax]()
	/// The `instantiate(…)` methods of an extension that declare a return type, in source order.
	public private(set) var instantiateFunctions = [InstantiateFunction]()

	/// An extension's `instantiate(…)` method, with the dependencies it takes.
	public struct InstantiateFunction {
		public let syntax: FunctionDeclSyntax
		public let initializer: Initializer
		/// The parameters without default values.
		public let dependencies: [Dependency]
	}

	public private(set) var conflictingMockFunctionSyntax: FunctionDeclSyntax?
	public private(set) var diagnostics = [Diagnostic]()
	public private(set) var uninitializedNonOptionalPropertyNames = [String]()
	/// How each `#if` condition that guards members SafeDI scans was evaluated, in source order.
	public private(set) var conditionalCompilationDecisions = [ConditionalCompilationDecision]()
	/// Every bare condition whose value decided which members SafeDI scans.
	public private(set) var consultedCompilationConditions = Set<String>()
	/// See `Instantiable.dependencyLabelsInUnselectedClauses`.
	public private(set) var dependencyLabelsInUnselectedClauses = [Instantiable.DependencyLabelInUnselectedClause]()
	/// See `Instantiable.dependencyLabelsInsideConditionalBlocks`.
	public private(set) var dependencyLabelsInsideConditionalBlocks = [String]()

	/// The initializer SafeDI selects for construction — the first in source
	/// order that fulfills this type's dependencies. `Instantiable.initializer`
	/// is populated from this, and mock generation emits construction code
	/// against this initializer's signature. Validation that only matters for
	/// the path SafeDI actually uses (e.g., diagnosing `Self.*` in default
	/// expressions) should gate on this initializer rather than walking
	/// `initializers`, which would false-positive on unused overloads.
	public var canonicalConstructionInitializer: Initializer? {
		initializers.first(where: { $0.isValid(forFulfilling: dependencies) })
	}

	/// The declaration's initializers other than the given canonical construction initializer, in the order of
	/// `initializersInEveryClause`, which SafeDI never constructs the type with, from every clause of every member
	/// `#if` block: the generated initializer
	/// of a seam is unconditional, so one it would redeclare in any clause is a redeclaration, and what this reports
	/// does not depend on the clauses the evaluator selects, which keeps scan's cache of it sound.
	private func otherConstructionInitializers(besides canonicalConstructionInitializer: Initializer?) -> [Initializer] {
		guard let canonicalConstructionInitializer else { return initializersInEveryClause }
		var skippedCanonical = false
		return initializersInEveryClause.filter { initializer in
			if !skippedCanonical, initializer == canonicalConstructionInitializer {
				skippedCanonical = true
				return false
			} else {
				return true
			}
		}
	}

	public static let macroName = "Instantiable"
	public static let instantiateMethodName = "instantiate"
	public static let mockMethodName = "mock"
	/// The names SafeDI matches by name that the declaration has spelled so far, each once, without the backticks they
	/// were written with. Two names have one `spelledAsIdentifier` spelling exactly when they have the same bytes here.
	private var matchedNamesWithoutBackticks = [String]()
	/// The bytes of each of `matchedNamesWithoutBackticks`, which a name is looked up by: a declaration can match
	/// thousands of names, and comparing a name with each earlier one makes reading the declaration quadratic.
	private var bytesOfMatchedNames = Set<[UInt8]>()
	/// The first `spelledAsIdentifier` spelling of `matchedNamesWithoutBackticks` equal to each, by the spelling, once one
	/// of them holds a byte outside ASCII; `nil` before. Two names of ASCII bytes alone are equal as `String`s only when
	/// their bytes are, so until then no name can be encoded differently from another, and no name is spelled.
	private var firstSpellingsOfMatchedNames: [String: String]?
	/// Names the overrides of a generated mock cannot declare as they spell them: `Type` and `Protocol` are no member
	/// names unescaped, and an initializer parameter named `self` hides the instance it assigns to.
	private static let namesGeneratedMocksCannotDeclare: Set = ["self", "Type", "Protocol"]

	public func walk(_ node: some ConcreteDeclSyntaxProtocol) {
		super.walk(node)
	}

	public func walk(_ node: ExtensionDeclSyntax) {
		super.walk(node)
	}

	// MARK: DeclarationType

	public enum DeclarationType {
		/// A concrete type declaration.
		case concreteDecl
		/// An extension declaration.
		case extensionDecl

		var isTypeDefinition: Bool {
			switch self {
			case .concreteDecl:
				true
			case .extensionDecl:
				false
			}
		}

		var isExtension: Bool {
			switch self {
			case .concreteDecl:
				false
			case .extensionDecl:
				true
			}
		}
	}

	public var instantiables: [Instantiable] {
		// Set in place: an `Instantiable` is large, and copying each into another array costs a scan more than
		// setting two of its fields does.
		var instantiables = instantiablesWithoutUnselectedClauses
		for index in instantiables.indices {
			instantiables[index].dependencyLabelsInUnselectedClauses = dependencyLabelsInUnselectedClauses
			instantiables[index].dependencyLabelsInsideConditionalBlocks = dependencyLabelsInsideConditionalBlocks
		}
		return instantiables
	}

	private var instantiablesWithoutUnselectedClauses: [Instantiable] {
		switch declarationType {
		case .concreteDecl:
			if let instantiableType, let instantiableDeclarationType {
				// Selecting the initializer validates each candidate against the dependencies, so it is selected once.
				let canonicalConstructionInitializer = canonicalConstructionInitializer
				var instantiable = Instantiable(
					instantiableType: instantiableType,
					isRoot: isRoot,
					generatesDependencyTree: generatesDependencyTree,
					initializer: canonicalConstructionInitializer,
					otherInitializers: otherConstructionInitializers(besides: canonicalConstructionInitializer),
					additionalInstantiables: additionalInstantiables,
					dependencies: dependencies,
					declarationType: instantiableDeclarationType.asDeclarationType,
					access: instantiableAccess,
					enclosingTypeAccess: enclosingTypeAccess,
					enclosingExtensionAccess: enclosingExtensionAccess,
					generatedInitializerAttributes: generatedInitializerAttributes,
					mockAttributes: mockAttributes,
					generateMock: generateMock,
					mockGenerationArgumentRange: mockGenerationArgumentRange,
					mockOnly: mockOnly,
					mockInitializer: mockInitializer,
					mockReturnType: mockReturnType,
					customMockName: customMockName,
					mockDeclarationLocation: mockDeclarationLocation,
					mockDeclarationAccess: mockDeclarationAccess,
					declarationLocation: instantiableDeclarationLocation,
					conformanceListNamesSendable: conformanceListNamesSendable,
					conformanceListNamesUncheckedSendable: conformanceListNamesUncheckedSendable,
					attributesNameMainActor: attributesNameMainActor,
					mayTakeIsolationFromElsewhere: mayTakeIsolationFromElsewhere,
					conformanceListNamesOtherTypes: conformanceListNamesOtherTypes,
				)
				if generatesDependencyTree {
					instantiable.typeAliasAttributes = typeAliasAttributes
				}
				return [instantiable]
			} else {
				return []
			}
		case .extensionDecl:
			if extensionInstantiables.isEmpty, mockOnly, let mockReturnType {
				// mockOnly extensions without instantiate() still produce an Instantiable
				// so the type is registered in the mock scope map. Use the extended
				// type (instantiableType) as the concrete type — not mockReturnType,
				// which may be a protocol from fulfillingAdditionalTypes.
				return [
					Instantiable(
						instantiableType: instantiableType ?? mockReturnType,
						isRoot: isRoot,
						initializer: nil,
						additionalInstantiables: additionalInstantiables,
						dependencies: [],
						declarationType: .extensionType,
						access: instantiableAccess,
						enclosingTypeAccess: enclosingTypeAccess,
						enclosingExtensionAccess: enclosingExtensionAccess,
						generatedInitializerAttributes: generatedInitializerAttributes,
						mockAttributes: mockAttributes,
						generateMock: generateMock,
						mockGenerationArgumentRange: mockGenerationArgumentRange,
						mockOnly: mockOnly,
						mockInitializer: mockInitializer,
						mockReturnType: mockReturnType,
						customMockName: customMockName,
						mockDeclarationLocation: mockDeclarationLocation,
						mockDeclarationAccess: mockDeclarationAccess,
						declarationLocation: instantiableDeclarationLocation,
					),
				]
			} else {
				// mockInitializer may be set after extensionInstantiables are built
				// (visit order depends on source order). Patch it in here.
				return extensionInstantiables.map { instantiable in
					guard instantiable.mockInitializer == nil, let mockInitializer else {
						return instantiable
					}
					var patched = instantiable
					patched.mockInitializer = mockInitializer
					patched.mockReturnType = mockReturnType
					patched.mockDeclarationLocation = mockDeclarationLocation
					patched.mockDeclarationAccess = mockDeclarationAccess
					return patched
				}
			}
		}
	}

	// MARK: Private

	/// How the walked declaration constructs its type, set once the declaration is found to carry
	/// `@Instantiable`, which is when its members matter.
	private var instantiableConstruction: SafeDIContentContext.InstantiableMembers.Construction?
	private var instantiableDeclarationType: ConcreteDeclType?

	private var extensionInstantiables = [Instantiable]()

	private let declarationType: DeclarationType
	private let parentType: TypeDescription?
	private let enclosingTypeAccess: [AccessDeclaration]
	private let enclosingExtensionAccess: AccessDeclaration?
	/// See `Instantiable.typeAliasAttributes`.
	private var typeAliasAttributes: String?
	private let conditionalCompilation: ConditionalCompilationHandling
	private let sourceLocationConverter: SourceLocationConverter?
	/// The `#if` clauses the evaluator selected for scanning.
	private var activeIfConfigClauses = Set<SyntaxIdentifier>()

	/// The location of the decorated declaration, recorded when the declaration is visited with a converter.
	private var instantiableDeclarationLocation: Dependency.DeclarationLocation?
	/// The access the decorated type declaration or extension spells, recorded when it is visited, before any
	/// instantiable or mock method is found in it.
	private var instantiableAccess = AccessDeclaration(level: .internal)
	/// See `Instantiable.conformanceListNamesSendable`.
	private var conformanceListNamesSendable = false
	/// See `Instantiable.conformanceListNamesUncheckedSendable`.
	private var conformanceListNamesUncheckedSendable = false
	/// See `Instantiable.attributesNameMainActor`.
	private var attributesNameMainActor = false
	/// See `Instantiable.mayTakeIsolationFromElsewhere`.
	private var mayTakeIsolationFromElsewhere = false
	/// See `Instantiable.conformanceListNamesOtherTypes`.
	public private(set) var conformanceListNamesOtherTypes = false

	/// Whether the walk reports `diagnostics`, which only the macro reads: SafeDITool, which evaluates `#if` blocks, trusts
	/// what the macro rejects, so its walk skips the checks whose only result is a diagnostic.
	private var reportsDiagnostics: Bool {
		switch conditionalCompilation {
		case .scanAllClauses:
			true
		case .evaluate:
			false
		}
	}

	/// Diagnoses each of `parameters` whose name is encoded differently from a name SafeDI matches it by, as
	/// `diagnoseNameEncodedDifferently(_:at:)` does. A parameter named `_` names nothing.
	private func diagnoseNamesEncodedDifferently(amongParametersOf parameters: FunctionParameterListSyntax) {
		for parameter in parameters where reportsDiagnostics {
			let name = parameter.secondName ?? parameter.firstName
			if name.tokenKind != .wildcard {
				diagnoseNameEncodedDifferently(name.text, at: name)
			}
		}
	}

	/// Diagnoses `name`, a name SafeDI matches by name – a dependency's, an alias's fulfilling property's, or a
	/// parameter's of an initializer, `instantiate(…)`, or a hand-written mock – as written, at `node`, when its
	/// `spelledAsIdentifier` spelling is equal as a `String` to that of a name the declaration spells before it but
	/// differs from it in UTF-8 bytes. Swift compares names byte for byte, so the declaration compiles, while SafeDI,
	/// which matches names as `String`s, would take the two for one. Each spelling is reported once, where it first
	/// appears. No fix-it is offered: neither spelling is evidently the one to keep.
	private func diagnoseNameEncodedDifferently(_ name: String, at node: some SyntaxProtocol) {
		// Spelling a name lexes it, so names are compared without backticks, which needs no lexing, and spelled
		// only once one holds a byte outside ASCII.
		guard reportsDiagnostics else {
			return
		}
		let nameWithoutBackticks = name.spelledWithoutBackticks
		guard bytesOfMatchedNames.insert(Array(nameWithoutBackticks.utf8)).inserted else {
			return
		}
		matchedNamesWithoutBackticks.append(nameWithoutBackticks)
		if firstSpellingsOfMatchedNames == nil, nameWithoutBackticks.utf8.contains(where: { $0 >= 0x80 }) {
			firstSpellingsOfMatchedNames = Dictionary(
				matchedNamesWithoutBackticks.dropLast().map { ($0.spelledAsIdentifier, $0.spelledAsIdentifier) },
				uniquingKeysWith: { first, _ in first },
			)
		}
		guard firstSpellingsOfMatchedNames != nil else {
			return
		}
		let spelledName = nameWithoutBackticks.spelledAsIdentifier
		if let earlierName = firstSpellingsOfMatchedNames?[spelledName] {
			hasNamesEncodedDifferently = true
			diagnostics.append(Diagnostic(
				node: node,
				message: FixableInstantiableError.namesEncodedDifferently(earlierName: earlierName, laterName: spelledName).diagnostic,
			))
		} else {
			firstSpellingsOfMatchedNames?[spelledName] = spelledName
		}
	}

	/// Diagnoses `parameter`, a dependency parameter of `instantiate(…)` named `_`, among `parameters`, the method's
	/// parameters. The fix-it names the parameter after its argument label, the name a call already spells, unless
	/// that name is `_`, is reserved, is one a generated mock's overrides cannot declare (`self`, `Type`, or `Protocol`),
	/// or is another parameter's name or the name the fix-it gives another dependency parameter named `_`,
	/// which two parameters cannot share.
	private func diagnoseUnnamedDependency(_ parameter: FunctionParameterSyntax, among parameters: FunctionParameterListSyntax) {
		let name = parameter.secondName ?? parameter.firstName
		let otherNames = Set(parameters.lazy.filter { $0.id != parameter.id }.map { otherParameter in
			let otherName = otherParameter.secondName ?? otherParameter.firstName
			return otherName.tokenKind == .wildcard && otherParameter.defaultValue == nil
				? otherParameter.firstName.spelledAsParameterName
				: otherName.spelledAsParameterName
		})
		if let secondName = parameter.secondName,
		   parameter.firstName.tokenKind != .wildcard,
		   case let newName = parameter.firstName.spelledAsParameterName,
		   ReservedName(reserving: newName) == nil,
		   !Self.namesGeneratedMocksCannotDeclare.contains(parameter.firstName.text.spelledWithoutBackticks),
		   !otherNames.contains(newName)
		{
			// `first _: First` becomes `first: First`.
			var fixedParameter = parameter
			fixedParameter.firstName = parameter.firstName.with(\.trailingTrivia, secondName.trailingTrivia)
			fixedParameter.secondName = nil
			diagnostics.append(Diagnostic(
				node: name,
				error: FixableInstantiableError.unnamedInstantiateDependency(argumentLabel: parameter.firstName.text.spelledWithoutBackticks),
				changes: [
					.replace(
						oldNode: Syntax(parameter),
						newNode: Syntax(fixedParameter),
					),
				],
			))
		} else {
			diagnostics.append(Diagnostic(
				node: name,
				message: FixableInstantiableError.unnamedInstantiateDependency(argumentLabel: name.text).diagnostic,
			))
		}
	}

	/// Diagnoses `type`, the type of a dependency SafeDI supplies, when it names an opaque type (`some P`): generated
	/// code spells a dependency's type (a mock's parameter or override closure, a seam's parameter), and only the
	/// declaration that writes `some P` can spell it. Where every `some` is the type itself, what an optional wraps, an
	/// array's element or a dictionary's value, the fix-it spells each as `any`, which takes the same values, or every
	/// value the type takes and more inside a collection (`ExistentialReplacement`). Anywhere else, such as a generic
	/// type's argument, `any` can name a type that takes none of its values (`Box<any P>` takes no `Box<Impl>`), so
	/// the error offers no fix-it.
	private func diagnoseOpaqueDependencyType(_ type: TypeSyntax) {
		guard reportsDiagnostics, let replacement = Self.existentialReplacement(of: type) else {
			return
		}
		switch replacement {
		case .takesSameValues, .takesMoreValues:
			let existentialType = OpaqueTypeSpelledAsExistential().rewrite(type)
			diagnostics.append(Diagnostic(
				node: type,
				error: FixableInstantiableError.opaqueDependencyType(
					spelling: type.trimmedDescription,
					existentialSpelling: existentialType.trimmedDescription,
					takesMoreValues: replacement == .takesMoreValues,
				),
				changes: [
					.replace(
						oldNode: Syntax(type),
						newNode: existentialType,
					),
				],
			))
		case .takesOtherValues:
			diagnostics.append(Diagnostic(
				node: type,
				message: FixableInstantiableError.opaqueDependencyTypeInsideAnotherType(spelling: type.trimmedDescription).diagnostic,
			))
		}
	}

	/// Reports that `name`, which generated code binds or refers to, collides with `reservation`, naming it without the
	/// backticks it was written with, as prose names it.
	/// No fix-it is offered: SafeDI matches dependencies by label, so a new name could fulfill, or be fulfilled
	/// by, a different dependency without any error, and nothing this visitor sees can rule that out.
	private func diagnose(_ name: String, reservedAs reservation: ReservedName, at node: some SyntaxProtocol) {
		diagnostics.append(Diagnostic(
			node: node,
			message: FixableInstantiableError.reservedName(name: name.spelledWithoutBackticks, reservation: reservation).diagnostic,
		))
	}

	/// Where `node` begins after its leading trivia – its first attribute for a decorated declaration – or `nil` without a converter.
	private func declarationLocation(of node: some SyntaxProtocol) -> Dependency.DeclarationLocation? {
		sourceLocationConverter.map { sourceLocationConverter in
			sourceLocationConverter.declarationLocation(for: node.positionAfterSkippingLeadingTrivia)
		}
	}

	/// The range of `node`’s text, excluding its leading and trailing trivia, or `nil` without a converter.
	private func sourceRange(of node: some SyntaxProtocol) -> Dependency.SourceRange? {
		sourceLocationConverter.map { sourceLocationConverter in
			sourceLocationConverter.sourceRange(of: node)
		}
	}

	private func visitDecl(_ node: some ConcreteDeclSyntaxProtocol) -> SyntaxVisitorContinueKind {
		let nodeDeclarationType: TypeDescription = if let parentType {
			.nested(
				name: node.name.text,
				parentType: parentType,
			)
		} else {
			.simple(name: node.name.text)
		}
		guard declarationType.isTypeDefinition else {
			return .skipChildren
		}
		guard let macro = node.attributes.instantiableMacro else {
			// Not an instantiable type. We do not care.
			return .skipChildren
		}
		guard instantiableConstruction == nil else {
			return .skipChildren
		}
		instantiableConstruction = .initializer(ConstructionInitializerCandidates(declaration: node))
		instantiableDeclarationType = node.declType
		instantiableDeclarationLocation = declarationLocation(of: node)

		instantiableType = nodeDeclarationType
		processAttributes(node.attributes, on: macro)
		processModifiers(on: node)
		instantiableAccess = node.modifiers.access(introducedBy: node.keyword, sourceLocationConverter: sourceLocationConverter)
		attributesNameMainActor = node.attributes.namesMainActor
		mayTakeIsolationFromElsewhere = node.attributes.mayNameAnotherGlobalActor
		typeAliasAttributes = Self.typeAliasAttributes(of: node)
		for inheritedType in node.inheritanceClause?.inheritedTypes ?? [] {
			let conformance = inheritedType.type.typeDescription
			if Self.isSendable(conformance) {
				conformanceListNamesSendable = true
			} else if !Self.isInstantiable(conformance) {
				conformanceListNamesOtherTypes = true
				if Self.isUncheckedSendable(conformance) {
					conformanceListNamesUncheckedSendable = true
				} else {
					mayTakeIsolationFromElsewhere = true
				}
			}
		}

		return .visitChildren
	}

	private func processAttributes(_: AttributeListSyntax, on macro: AttributeSyntax) {
		func processIsRoot() {
			isRoot = macro.isRootValue
		}
		func processGenerateDependencyTree() {
			generatesDependencyTree = macro.generatesDependencyTreeValue
		}
		func processFulfillingAdditionalTypesParameter() {
			guard let fulfillingAdditionalTypesExpression = macro.fulfillingAdditionalTypes,
			      let fulfillingAdditionalTypesArray = ArrayExprSyntax(fulfillingAdditionalTypesExpression)
			else {
				// Nothing to do here.
				return
			}

			additionalInstantiables = fulfillingAdditionalTypesArray
				.elements
				.map(\.expression.typeDescription.asInstantiatedType)
		}
		func processGeneratedAttributes() {
			if let generatedAttributes = macro.generatedAttributesValue {
				generatedInitializerAttributes = generatedAttributes
				mockAttributes = generatedAttributes
			} else {
				generatedInitializerAttributes = macro.generatedInitializerAttributesValue
				mockAttributes = macro.mockAttributesValue
			}
		}
		func processGenerateMock() {
			// The macro rejects any other spelling, so an unreadable one generates no mock.
			generateMock = macro.mockGenerationValue ?? .none
			mockGenerationArgumentRange = macro.generateMock.flatMap { sourceRange(of: $0) }
		}
		func processMockOnly() {
			mockOnly = macro.mockOnlyValue
		}
		func processCustomMockName() {
			customMockName = macro.customMockNameValue
		}

		processIsRoot()
		processGenerateDependencyTree()
		processFulfillingAdditionalTypesParameter()
		processGeneratedAttributes()
		processGenerateMock()
		processMockOnly()
		processCustomMockName()
	}

	/// Reports a `private` or `fileprivate` type, which the code SafeDI generates in another file can never construct.
	/// Any other access can suit the code that constructs the type; SafeDITool checks that code, which it generates.
	private func processModifiers(on node: some ConcreteDeclSyntaxProtocol) {
		if reportsDiagnostics, let (modifiedNode, accessLevel) = node.removingPrivateOrFilePrivateModifier(keyword: \.keyword) {
			diagnostics.append(Diagnostic(
				node: node,
				error: FixableInstantiableError.privateOrFilePrivateType(accessLevel),
				changes: [
					.replace(
						oldNode: Syntax(node),
						newNode: Syntax(modifiedNode),
					),
				],
			))
		}
	}
}

/// Rewrites each opaque type (`some P`) of a type into the existential spelled with `any` in its place (`any P`).
/// An existential (`any P`) there stays `any`: it can sit only in a dictionary's key, which spells no `some`
/// (`existentialReplacement(of:)`), so the rewrite neither changes it nor needs to look inside it.
private final class OpaqueTypeSpelledAsExistential: SyntaxRewriter {
	override func visit(_ node: SomeOrAnyTypeSyntax) -> TypeSyntax {
		var existential = node
		existential.someOrAnySpecifier = node.someOrAnySpecifier.with(\.tokenKind, .keyword(.any))
		return TypeSyntax(existential)
	}
}

/// Finds whether a type names an opaque type (`some P`) anywhere in it.
private final class OpaqueTypeFinder: SyntaxVisitor {
	private(set) var findsOpaqueType = false

	override func visit(_ node: SomeOrAnyTypeSyntax) -> SyntaxVisitorContinueKind {
		if node.someOrAnySpecifier.tokenKind == .keyword(.some) {
			findsOpaqueType = true
		}
		return .visitChildren
	}

	static func spellsOpaqueType(_ type: TypeSyntax) -> Bool {
		let finder = OpaqueTypeFinder(viewMode: .sourceAccurate)
		finder.walk(type)
		return finder.findsOpaqueType
	}
}

/// What a dependency's type spelled with `any` in place of each `some` takes, compared with the type as written.
private enum ExistentialReplacement: Int, Comparable {
	/// Every `some` is the type itself, or what an optional wraps: `any P` takes exactly the values `some P` takes.
	case takesSameValues
	/// Some `some` is an array's element or a dictionary's value: `[any P]` takes every `[some P]`, which converts.
	case takesMoreValues
	/// Some `some` is anywhere else, such as a generic type's argument: `Box<any P>` takes no `Box<Impl>`.
	case takesOtherValues

	static func < (lhs: Self, rhs: Self) -> Bool {
		lhs.rawValue < rhs.rawValue
	}
}

extension InstantiableVisitor {
	/// What `type` spelled with `any` in place of each `some` takes, or `nil` when `type` names no opaque type.
	fileprivate static func existentialReplacement(of type: TypeSyntax) -> ExistentialReplacement? {
		if let opaqueType = type.as(SomeOrAnyTypeSyntax.self), opaqueType.someOrAnySpecifier.tokenKind == .keyword(.some) {
			OpaqueTypeFinder.spellsOpaqueType(opaqueType.constraint) ? .takesOtherValues : .takesSameValues
		} else if let wrappedType = type.as(OptionalTypeSyntax.self)?.wrappedType
			?? type.as(ImplicitlyUnwrappedOptionalTypeSyntax.self)?.wrappedType
			?? parenthesizedType(of: type)
		{
			existentialReplacement(of: wrappedType)
		} else if let arrayType = type.as(ArrayTypeSyntax.self) {
			existentialReplacement(of: arrayType.element).map { max($0, .takesMoreValues) }
		} else if let dictionaryType = type.as(DictionaryTypeSyntax.self), !OpaqueTypeFinder.spellsOpaqueType(dictionaryType.key) {
			existentialReplacement(of: dictionaryType.value).map { max($0, .takesMoreValues) }
		} else {
			OpaqueTypeFinder.spellsOpaqueType(type) ? .takesOtherValues : nil
		}
	}

	/// The type `type` holds in parentheses, `(some P)`, which is that type, or `nil` when `type` is no such tuple.
	private static func parenthesizedType(of type: TypeSyntax) -> TypeSyntax? {
		guard let tupleType = type.as(TupleTypeSyntax.self),
		      tupleType.elements.count == 1,
		      let element = tupleType.elements.first,
		      element.firstName == nil,
		      element.ellipsis == nil
		else {
			return nil
		}
		return element.type
	}
}

extension InstantiableVisitor {
	/// Whether `conformance`, an entry of a declaration’s conformance list, is `Sendable` as the compiler checks it.
	fileprivate static func isSendable(_ conformance: TypeDescription) -> Bool {
		conformance == .simple(name: "Sendable") || conformance == .nested(name: "Sendable", parentType: .simple(name: "Swift"))
	}

	/// Whether `conformance`, an entry of a type declaration’s conformance list, is Swift’s `Sendable`, `@unchecked`.
	fileprivate static func isUncheckedSendable(_ conformance: TypeDescription) -> Bool {
		guard case let .attributed(type, _, attributes) = conformance else { return false }
		return attributes.contains("unchecked") && isSendable(type)
	}

	/// Whether `conformance`, an entry of a type declaration’s conformance list, is SafeDI’s `Instantiable`. Only an
	/// extension spells `@retroactive`.
	fileprivate static func isInstantiable(_ conformance: TypeDescription) -> Bool {
		conformance == .simple(name: "Instantiable") || conformance == .nested(name: "Instantiable", parentType: .simple(name: "SafeDI"))
	}
}

// MARK: - SourceLocationConverter

extension SourceLocationConverter {
	func declarationLocation(for position: AbsolutePosition) -> Dependency.DeclarationLocation {
		let location = location(for: position)
		return Dependency.DeclarationLocation(filePath: location.file, line: location.line, column: location.column)
	}

	/// The range of `node`’s text, excluding its leading and trailing trivia.
	func sourceRange(of node: some SyntaxProtocol) -> Dependency.SourceRange {
		let start = location(for: node.positionAfterSkippingLeadingTrivia)
		let end = location(for: node.endPositionBeforeTrailingTrivia)
		return Dependency.SourceRange(
			startLine: start.line,
			startColumn: start.column,
			endLine: end.line,
			endColumn: end.column,
		)
	}
}

extension InstantiableVisitor {
	/// The attributes of an alias of the type `declaration` declares, or `nil` where there can be none
	/// (`Instantiable.typeAliasAttributes`), read from the declaration and each one around it.
	///
	/// Asks for each kind of declaration that can hold a type's. A cast to a protocol, such as `WithAttributesSyntax`, would make
	/// the runtime search every conformance of the executable, once for each kind of node.
	private static func typeAliasAttributes(of declaration: some SyntaxProtocol) -> String? {
		var attributes = [String]()
		for node in sequence(first: Syntax(declaration), next: \.parent) {
			let limits: (genericParameterClause: GenericParameterClauseSyntax?, attributes: AttributeListSyntax)
			if let declaration = node.as(ClassDeclSyntax.self) {
				limits = (declaration.genericParameterClause, declaration.attributes)
			} else if let declaration = node.as(StructDeclSyntax.self) {
				limits = (declaration.genericParameterClause, declaration.attributes)
			} else if let declaration = node.as(EnumDeclSyntax.self) {
				limits = (declaration.genericParameterClause, declaration.attributes)
			} else if let declaration = node.as(ActorDeclSyntax.self) {
				limits = (declaration.genericParameterClause, declaration.attributes)
			} else if node.is(ExtensionDeclSyntax.self) {
				return nil
			} else {
				continue
			}
			guard limits.genericParameterClause == nil, let spellings = limits.attributes.spellingOfAttributesLimitingUse else { return nil }
			attributes += spellings.filter { !attributes.contains($0) }
		}
		return attributes.joined(separator: " ")
	}
}
